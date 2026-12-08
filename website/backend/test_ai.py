"""Tests for Step 2: AI service (EN/TA/HI) and backend /api/ai/analyze/{id} + down-service resilience."""
import os
import sys
import unittest
from unittest.mock import AsyncMock, patch

import httpx

os.environ["RESQNET_DB"] = "sqlite:///./test_ai.db"
if os.path.exists("test_ai.db"):
    os.remove("test_ai.db")

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "ai_service")))
from analyzer import AnalyzeRequest, LLMAnalyzer, NearbyIncident, RuleBasedAnalyzer  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import _build_ai_payload, app  # noqa: E402
from app.models import Incident  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class AITests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_ai.db"):
            os.remove("test_ai.db")

    def test_multilingual_analyzer(self):
        az = RuleBasedAnalyzer()
        en = az.analyze(AnalyzeRequest(description="People trapped in rising water", type="other", people_affected=5, lat=10.66, lng=77.01))
        self.assertEqual(en.category, "flood")
        self.assertIn(en.suggested_priority, ("high", "critical"))
        self.assertIn("rescue_boat", en.required_resources)

        ta = az.analyze(AnalyzeRequest(description="வெள்ளம் தண்ணீர் குழந்தை சிக்கி உதவி", type="other", people_affected=4, lat=10.66, lng=77.01))
        self.assertEqual(ta.category, "flood")
        self.assertIn("Tamil", ta.reason)

        hi = az.analyze(AnalyzeRequest(description="बाढ़ का पानी बढ़ रहा है, डूब रहे हैं", type="other", people_affected=3, lat=10.66, lng=77.01))
        self.assertEqual(hi.category, "flood")
        self.assertIn("Hindi", hi.reason)

        # New fields + nearby similarity + LLM fallback without API key
        dup = az.analyze(AnalyzeRequest(
            description="People trapped inside flooded house near school",
            type="other", original_type="Flooding", severity="High",
            injured_count=1, trapped_count=2, required_assistance=["Boat", "Ambulance"],
            people_affected=4, lat=10.66, lng=77.01,
            nearby_incidents=[NearbyIncident(id=99, description="People trapped inside flooded house near school", lat=10.66, lng=77.01)],
        ))
        self.assertTrue(dup.is_possible_duplicate)
        self.assertEqual(dup.possible_duplicate_of, 99)
        self.assertIn("ambulance", dup.required_resources)

        llm = LLMAnalyzer()
        llm_res = llm.analyze(AnalyzeRequest(description="Fire in market", type="fire", lat=10.66, lng=77.01))
        self.assertEqual(llm_res.category, "fire")

    def test_backend_ai_endpoint_and_fallback(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        inc_id = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "ai-dev-1", "type": "flood", "description": "People trapped, rising water",
            "people_affected": 4, "latitude": 10.66, "longitude": 77.01, "gps_accuracy_m": 10,
        }).json()["id"]

        # 1. When AI service is down, backend returns 503 and stays healthy
        with patch("app.main.httpx.AsyncClient.post", side_effect=httpx.ConnectError("Connection refused")):
            r = self.c.post(f"/api/ai/analyze/{inc_id}", headers=H)
            self.assertEqual(r.status_code, 503)
        self.assertEqual(self.c.get("/api/health").status_code, 200)

        # 2. When AI service responds, result is persisted in ai_assessments and returned on incident
        mock_resp = httpx.Response(200, request=httpx.Request("POST", "http://localhost:8001/analyze"), json={
            "category": "flood",
            "suggested_priority": "critical",
            "required_resources": ["rescue_boat", "life_jackets"],
            "reason": "Language: English; category 'flood'. AI suggestion only.",
            "is_possible_duplicate": False,
        })
        with patch("app.main.httpx.AsyncClient.post", new=AsyncMock(return_value=mock_resp)):
            r = self.c.post(f"/api/ai/analyze/{inc_id}", headers=H)
            self.assertEqual(r.status_code, 200, r.text)
            self.assertEqual(r.json()["suggested_priority"], "critical")

        inc = self.c.get(f"/api/incidents/{inc_id}", headers=H).json()
        self.assertIsNotNone(inc["ai_assessment"])
        self.assertEqual(inc["ai_assessment"]["category"], "flood")

        # Verify no PII (name or phone) is included in AI payload
        from app.database import SessionLocal
        with SessionLocal() as db:
            row = db.get(Incident, inc_id)
            payload = _build_ai_payload(db, row)
            self.assertNotIn("phone", payload)
            self.assertNotIn("reporter_name", payload)


if __name__ == "__main__":
    unittest.main()
