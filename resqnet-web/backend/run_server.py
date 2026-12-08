"""Production entry point: runs the website backend AND the Firestore bridge in one process.

Hosting platforms with a free tier (e.g. Render) allow one web service, so the bridge runs as a
background thread next to the API instead of as a separate worker.

    python run_server.py

Environment:
    PORT                          port to listen on (set by the host; default 8000)
    FIREBASE_SERVICE_ACCOUNT_JSON full service-account key JSON (enables the bridge)
    RESQNET_MOBILE_KEY            shared with the bridge automatically
    RESQNET_BRIDGE=0              turn the bridge off
"""
import logging
import os
import threading
import time

import httpx
import uvicorn

log = logging.getLogger("run_server")
PORT = int(os.getenv("PORT", "8000"))


def run_bridge():
    if os.getenv("RESQNET_BRIDGE", "1") == "0":
        log.info("bridge disabled by RESQNET_BRIDGE=0")
        return
    has_key = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON") or os.path.exists(
        os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "serviceAccountKey.json"))
    if not has_key:
        log.warning("no Firebase key found; the website runs WITHOUT the Firestore bridge")
        return
    api = f"http://127.0.0.1:{PORT}"
    for _ in range(120):  # wait for the API to come up
        try:
            httpx.get(f"{api}/api/health", timeout=2)
            break
        except Exception:
            time.sleep(1)
    import firestore_bridge as fb

    while True:  # never let a Firestore hiccup kill the thread
        try:
            fb.Bridge(fb.FirestoreRestIO(), api=api).run_forever()
        except Exception:
            log.exception("bridge crashed; restarting in 10 s")
            time.sleep(10)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    logging.getLogger("httpx").setLevel(logging.WARNING)
    threading.Thread(target=run_bridge, daemon=True, name="bridge").start()
    uvicorn.run("app.main:app", host="0.0.0.0", port=PORT, proxy_headers=True, forwarded_allow_ips="*")
