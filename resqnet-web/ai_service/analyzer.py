"""AI triage analyzer with a pluggable interface.

Starts rule/keyword based (English, Tamil, Hindi) and supports an optional
LLMAnalyzer behind RESQNET_AI_MODE=llm that falls back to rules on any error.
No PII (names or phone numbers) is ever sent to the LLM.
"""
import json
import os
import re
from typing import Optional, Protocol

import httpx
from pydantic import BaseModel, Field


class NearbyIncident(BaseModel):
    id: int
    description: str = ""
    lat: float
    lng: float


class AnalyzeRequest(BaseModel):
    description: str = ""
    type: str = "other"
    original_type: Optional[str] = None
    severity: Optional[str] = None
    people_affected: int = Field(default=1, ge=1, le=10000)
    injured_count: int = Field(default=0, ge=0, le=10000)
    trapped_count: int = Field(default=0, ge=0, le=10000)
    required_assistance: list[str] = Field(default_factory=list)
    lat: float
    lng: float
    nearby_incidents: list[NearbyIncident] = Field(default_factory=list)


class AnalyzeResponse(BaseModel):
    category: str
    suggested_priority: str
    required_resources: list[str]
    reason: str
    is_possible_duplicate: bool = False
    possible_duplicate_of: Optional[int] = None


class BaseAnalyzer(Protocol):
    def analyze(self, req: AnalyzeRequest) -> AnalyzeResponse:
        ...


CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "flood": [
        "flood", "water", "rising", "submerged", "boat", "rain", "drown",
        "வெள்ளம்", "தண்ணீர்", "மழை", "vellam", "thanni",
        "बाढ़", "पानी", "डूब", "जलभराव", "baadh", "pani",
    ],
    "medical": [
        "medical", "bleeding", "injured", "unconscious", "heart", "breathing", "ambulance", "hospital", "pregnant", "accident",
        "காயம்", "மருத்துவம்", "ரத்தம்", "மயக்கம்", "ஆம்புலன்ஸ்",
        "घायल", "खून", "बेहोश", "अस्पताल", "एम्बुलेंस", "चोट",
    ],
    "fire": [
        "fire", "smoke", "burn", "flame", "explosion", "cylinder",
        "தீ", "புகை", "எரி", "thee",
        "आग", "धुआं", "जल", "aag",
    ],
    "evacuation": [
        "evacuate", "evacuation", "stranded", "trapped", "shelter", "rescue",
        "சிக்கி", "வெளியேற்றம்", "உதவி", "மீட்பு",
        "फंसा", "फंसे", "निकाल", "मदद", "बचाव", "madad",
    ],
    "landslide": [
        "landslide", "mud", "debris", "buried", "hill", "collapse",
        "நிலச்சரிவு", "மண்", "இடிந்து",
        "भूस्खलन", "मिट्टी", "दब", "मलबा",
    ],
    "earthquake": [
        "earthquake", "tremor", "building collapsed", "rubble",
        "நிலநடுக்கம்", "கட்டிடம்",
        "भूकंप", "इमारत",
    ],
}

URGENCY_KEYWORDS: list[str] = [
    "trapped", "drowning", "bleeding", "unconscious", "critical", "urgent", "child", "children",
    "elderly", "pregnant", "rising water", "collapsed", "buried", "no oxygen",
    "சிக்கி", "குழந்தை", "ரத்தம்", "மயக்கம்", "அவசரம்", "முதியவர்",
    "फंसा", "फंसे", "बच्चा", "बच्चे", "बेहोश", "गंभीर", "तुरंत", "खून",
]

RESOURCES_BY_CATEGORY: dict[str, list[str]] = {
    "flood": ["rescue_boat", "life_jackets", "drinking_water", "rope_kit"],
    "medical": ["ambulance", "paramedics", "first_aid_kit"],
    "fire": ["fire_truck", "water_tanker", "burn_kit"],
    "evacuation": ["evacuation_bus", "rescue_team", "food_packets"],
    "landslide": ["excavator", "search_and_rescue", "medical_team"],
    "earthquake": ["search_and_rescue", "sniffer_dog", "ambulance"],
    "other": ["general_rescue_team", "first_aid_kit"],
}


def detect_languages(text: str) -> list[str]:
    langs = []
    if any("\u0b80" <= ch <= "\u0bff" for ch in text):
        langs.append("Tamil")
    if any("\u0900" <= ch <= "\u097f" for ch in text):
        langs.append("Hindi")
    if any("a" <= ch.lower() <= "z" for ch in text):
        langs.append("English")
    return langs or ["Unknown"]


def _tokens(text: str) -> set[str]:
    return {w for w in re.findall(r"[\w\u0b80-\u0bff\u0900-\u097f]+", text.lower()) if len(w) >= 3}


def _find_possible_duplicate(req: AnalyzeRequest) -> Optional[int]:
    if not req.nearby_incidents:
        return None
    cur = _tokens(req.description)
    if not cur:
        return None
    for other in req.nearby_incidents:
        otok = _tokens(other.description)
        if not otok:
            continue
        union = cur | otok
        if union and (len(cur & otok) / len(union)) >= 0.4:
            return other.id
    return None


class RuleBasedAnalyzer:
    """Multilingual keyword + severity scorer. Drop-in replaceable by an LLM analyzer."""

    def analyze(self, req: AnalyzeRequest) -> AnalyzeResponse:
        combined = " ".join(filter(None, [req.description, req.original_type or "", " ".join(req.required_assistance)]))
        text = combined.strip().lower()
        langs = detect_languages(req.description or "")

        scores: dict[str, int] = {}
        matched_terms: list[str] = []
        for cat, kws in CATEGORY_KEYWORDS.items():
            hits = [k for k in kws if k in text]
            if hits:
                scores[cat] = len(hits)
                matched_terms.extend(hits[:2])

        if scores:
            category = max(scores, key=lambda c: scores[c])
        else:
            category = req.type if req.type in RESOURCES_BY_CATEGORY else "other"

        urgency_hits = [k for k in URGENCY_KEYWORDS if k in text]
        pts = len(urgency_hits) * 2
        if category in ("medical", "fire", "landslide", "earthquake"):
            pts += 3
        elif category in ("flood", "evacuation"):
            pts += 2

        sev = (req.severity or "").strip().lower()
        pts += {"critical": 5, "high": 3, "medium": 1, "low": 0}.get(sev, 0)
        if req.trapped_count > 0:
            pts += 4 + min(req.trapped_count, 4)
        if req.injured_count > 0:
            pts += 2 + min(req.injured_count, 4)
        if req.people_affected >= 10:
            pts += 3
        elif req.people_affected >= 4:
            pts += 2
        elif req.people_affected >= 2:
            pts += 1

        if pts >= 8 or sev == "critical" or req.trapped_count >= 2:
            priority = "critical"
        elif pts >= 5 or req.trapped_count > 0:
            priority = "high"
        elif pts >= 3:
            priority = "medium"
        else:
            priority = "low"

        resources = list(RESOURCES_BY_CATEGORY.get(category, RESOURCES_BY_CATEGORY["other"]))
        for item in req.required_assistance:
            slug = item.strip().lower().replace(" ", "_")
            if slug and slug not in resources:
                resources.append(slug)
        if req.injured_count > 0 and "ambulance" not in resources:
            resources.append("ambulance")
        if req.people_affected >= 5 and "food_packets" not in resources:
            resources.append("food_packets")

        dup_id = _find_possible_duplicate(req)
        reason_parts = [
            f"Language: {', '.join(langs)}",
            f"category '{category}'",
            f"{req.people_affected} people ({req.injured_count} injured, {req.trapped_count} trapped)",
        ]
        if matched_terms or urgency_hits:
            kws_preview = ", ".join(dict.fromkeys(matched_terms + urgency_hits[:3]))
            reason_parts.append(f"keywords: {kws_preview}")

        return AnalyzeResponse(
            category=category,
            suggested_priority=priority,
            required_resources=resources,
            reason="; ".join(reason_parts) + ". AI suggestion only — human coordinator decides.",
            is_possible_duplicate=dup_id is not None,
            possible_duplicate_of=dup_id,
        )


class LLMAnalyzer:
    """Optional LLM-backed analyzer (RESQNET_AI_MODE=llm). Never receives names or phones; falls back to rules."""

    def __init__(self, fallback: BaseAnalyzer | None = None):
        self.fallback = fallback or RuleBasedAnalyzer()

    def analyze(self, req: AnalyzeRequest) -> AnalyzeResponse:
        api_key = os.getenv("RESQNET_LLM_API_KEY", "").strip()
        if not api_key:
            return self.fallback.analyze(req)
        url = os.getenv("RESQNET_LLM_URL", "https://api.openai.com/v1/chat/completions")
        model = os.getenv("RESQNET_LLM_MODEL", "gpt-4o-mini")
        safe_payload = {
            "description": req.description,
            "type": req.type,
            "original_type": req.original_type,
            "severity": req.severity,
            "people_affected": req.people_affected,
            "injured_count": req.injured_count,
            "trapped_count": req.trapped_count,
            "required_assistance": req.required_assistance,
            "lat": req.lat,
            "lng": req.lng,
        }
        prompt = (
            "You are a disaster triage assistant. Return ONLY valid JSON with keys: "
            "category (flood|medical|fire|evacuation|landslide|earthquake|other), "
            "suggested_priority (critical|high|medium|low), required_resources (list of strings), "
            "reason (short string). Input: " + json.dumps(safe_payload, ensure_ascii=False)
        )
        try:
            resp = httpx.post(
                url,
                headers={"Authorization": f"Bearer {api_key}"},
                json={"model": model, "messages": [{"role": "user", "content": prompt}], "temperature": 0.1},
                timeout=6.0,
            )
            resp.raise_for_status()
            content = resp.json()["choices"][0]["message"]["content"]
            parsed = json.loads(content)
            dup_id = _find_possible_duplicate(req)
            return AnalyzeResponse(
                category=str(parsed.get("category") or req.type),
                suggested_priority=str(parsed.get("suggested_priority") or "medium").lower(),
                required_resources=[str(x) for x in parsed.get("required_resources", [])],
                reason=str(parsed.get("reason") or "LLM triage suggestion") + " AI suggestion only — human coordinator decides.",
                is_possible_duplicate=dup_id is not None,
                possible_duplicate_of=dup_id,
            )
        except Exception:
            return self.fallback.analyze(req)


def get_analyzer() -> BaseAnalyzer:
    if os.getenv("RESQNET_AI_MODE", "rules").strip().lower() == "llm":
        return LLMAnalyzer()
    return RuleBasedAnalyzer()
