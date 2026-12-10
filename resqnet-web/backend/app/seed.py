"""Demo data around Pollachi / Coimbatore. Safe to run repeatedly."""
from . import config
from .auth import hash_password
from .models import Hospital, RescueTeam, Resource, Shelter, User, VolunteerTask


def seed(db):
    if db.query(RescueTeam).count() == 0:
        db.add_all([
            RescueTeam(name="Team A - Water Rescue", capability="flood", capacity=8, available=True, latitude=10.6600, longitude=77.0100),
            RescueTeam(name="Team B - Evacuation", capability="evacuation", capacity=12, available=True, latitude=10.6200, longitude=77.0500),
            RescueTeam(name="Team C - Flood Boat", capability="flood", capacity=6, available=False, latitude=10.6580, longitude=77.0080),
            RescueTeam(name="Team D - Medical", capability="medical", capacity=5, available=True, latitude=10.6700, longitude=76.9900),
            RescueTeam(name="Team E - Fire", capability="fire", capacity=6, available=True, latitude=10.6500, longitude=77.0200),
            RescueTeam(name="Team F - General", capability="general", capacity=10, available=True, latitude=10.7000, longitude=77.0000),
        ])
        db.flush()
    if config.ADMIN_EMAIL and config.ADMIN_PASSWORD:
        # The environment is the source of truth for the coordinator login:
        # create it if missing, otherwise make sure it is a coordinator with this password.
        email = config.ADMIN_EMAIL.strip().lower()
        admin = db.query(User).filter(User.email == email).first()
        if admin is None:
            db.add(User(name="Coordinator", email=email, password_hash=hash_password(config.ADMIN_PASSWORD), role="coordinator"))
        else:
            admin.role = "coordinator"
            admin.password_hash = hash_password(config.ADMIN_PASSWORD)
        db.flush()
    if db.query(User).count() == 0 and config.SEED_DEMO_USERS:
        first_team = db.query(RescueTeam).order_by(RescueTeam.id).first()
        db.add_all([
            User(name="Chief Coordinator", email="admin@resqnet.local", password_hash=hash_password("admin123"), role="coordinator"),
            User(name="Team Alpha Lead", email="rescue@resqnet.local", password_hash=hash_password("rescue123"), role="rescue",
                 team_id=first_team.id if first_team else None),
            User(name="Volunteer Demo", email="volunteer@resqnet.local", password_hash=hash_password("volunteer123"), role="volunteer"),
        ])
    if db.query(Shelter).count() == 0:
        db.add_all([
            Shelter(name="Govt. School Relief Camp", capacity=300, available_capacity=240, latitude=10.6650, longitude=77.0150),
            Shelter(name="Community Hall Shelter", capacity=150, available_capacity=60, latitude=10.6400, longitude=77.0300),
            Shelter(name="District Hospital (temporary ward)", capacity=80, available_capacity=25, latitude=10.6550, longitude=77.0050),
        ])
    if db.query(VolunteerTask).count() == 0:
        db.add_all([
            VolunteerTask(title="Deliver drinking water crates", description="Transport 20 water crates to Govt. School Relief Camp.", location="Govt. School Relief Camp, Pollachi"),
            VolunteerTask(title="Assist shelter check-in desk", description="Help register displaced families and log headcount.", location="Community Hall Shelter, Pollachi"),
            VolunteerTask(title="Distribute first-aid kits", description="Coordinate medical kit distribution with District Hospital.", location="District Hospital, Pollachi"),
        ])
    if db.query(Hospital).count() == 0:
        db.add_all([
            Hospital(name="Pollachi Govt. Headquarters Hospital", beds_total=120, beds_available=34, latitude=10.6565, longitude=77.0040),
            Hospital(name="Kovai Trauma & Emergency Centre", beds_total=80, beds_available=18, latitude=10.6780, longitude=77.0180),
        ])
    if db.query(Resource).count() == 0:
        db.add_all([
            Resource(name="Inflatable Rescue Boats", category="boat", quantity=4, min_threshold=6, unit="boats", location="Pollachi Depot"),
            Resource(name="ALS Ambulances", category="ambulance", quantity=3, min_threshold=4, unit="vehicles", location="District Hospital"),
            Resource(name="Ready-to-Eat Food Packets", category="food", quantity=450, min_threshold=200, unit="packs", location="Govt. School Relief Camp"),
            Resource(name="Emergency Medicine Kits", category="medicine", quantity=15, min_threshold=25, unit="kits", location="Pollachi Depot"),
        ])
    db.commit()