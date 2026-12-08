"""Pretend to be the mobile app: python demo_sos.py [base_url]
Sends a mix of real-looking and fake SOS so you can see verification in the dashboard."""
import sys
import time

import httpx

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8000"
H = {"X-API-Key": "resqnet-mobile-dev-key"}

SAMPLES = [
    # real-looking
    dict(device_id="phone-101", type="flood", description="Four people trapped inside house, water rising fast",
         people_affected=4, latitude=10.6585, longitude=77.0085, gps_accuracy_m=10, phone="9876500001", reporter_name="Meena"),
    dict(device_id="phone-102", type="evacuation", description="Family with two children and an elderly woman need evacuation",
         people_affected=5, latitude=10.6420, longitude=77.0310, gps_accuracy_m=25, phone="9876500002", reporter_name="Karthik"),
    dict(device_id="phone-103", type="medical", description="Man unconscious and bleeding after wall collapsed, needs ambulance",
         people_affected=1, latitude=10.6710, longitude=76.9920, gps_accuracy_m=18, phone="9876500003"),
    # corroborating report of the first one (different device, same spot)
    dict(device_id="phone-104", type="flood", description="Water entering houses on our street, neighbours trapped",
         people_affected=6, latitude=10.6587, longitude=77.0088, gps_accuracy_m=30),
    # fakes
    dict(device_id="prank-1", type="other", description="test", latitude=0, longitude=0),
    dict(device_id="abroad-1", type="fire", description="asdf", latitude=51.5074, longitude=-0.1278),
]
for i in range(4):
    SAMPLES.append(dict(device_id="spammer-9", type="other", description="help", latitude=10.70 + i * 0.01, longitude=77.0))

for s in SAMPLES:
    r = httpx.post(f"{BASE}/api/sos", json=s, headers=H, timeout=10)
    d = r.json()
    print(f"{s['device_id']:<10} -> #{d['id']} {d['verification_status']:<13} trust={d['trust_score']:<3} priority={d['priority']}")
    time.sleep(0.6)
