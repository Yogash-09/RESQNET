"""Deployment-hardening checks. Run: python test_deploy_config.py"""
import importlib, os, sys

def load(**env):
    for k in ("RESQNET_ENV","RESQNET_SECRET","RESQNET_MOBILE_KEY","RESQNET_CORS_ORIGINS",
              "RESQNET_SEED_DEMO_USERS","RESQNET_DB","RESQNET_ALLOW_SIMULATION"):
        os.environ.pop(k, None)
    os.environ.update(env)
    sys.modules.pop("app.config", None)
    return importlib.import_module("app.config")

c = load()
assert c.SEED_DEMO_USERS and c.ALLOW_SIMULATION and c.CORS_ORIGINS == ["*"]
c.check_production_settings()  # dev: no error

c = load(RESQNET_ENV="production")
assert not c.SEED_DEMO_USERS and not c.ALLOW_SIMULATION
try:
    c.check_production_settings(); raise SystemExit("FAIL: insecure prod accepted")
except RuntimeError:
    pass

c = load(RESQNET_ENV="production", RESQNET_SECRET="x"*40, RESQNET_MOBILE_KEY="k"*20,
         RESQNET_CORS_ORIGINS="https://yogash-09.github.io")
c.check_production_settings()
assert c.CORS_ORIGINS == ["https://yogash-09.github.io"]

c = load(RESQNET_DB="postgres://u:p@h/db")
assert c.DATABASE_URL.startswith("postgresql://")
print("deploy config OK")
