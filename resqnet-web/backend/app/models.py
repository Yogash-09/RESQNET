from datetime import datetime, timezone

from sqlalchemy import (Boolean, Column, DateTime, Float, ForeignKey, Integer,
                        String, Text)
from sqlalchemy.orm import relationship

from .database import Base


def utcnow():
    return datetime.now(timezone.utc).replace(tzinfo=None)


class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True)
    name = Column(String(120), nullable=False)
    email = Column(String(200), unique=True, nullable=False, index=True)
    password_hash = Column(String(200), nullable=False)
    role = Column(String(20), nullable=False, default="coordinator")  # coordinator | rescue | volunteer
    team_id = Column(Integer, ForeignKey("rescue_teams.id"), nullable=True)
    team = relationship("RescueTeam")


class Incident(Base):
    __tablename__ = "incidents"
    id = Column(Integer, primary_key=True)
    reporter_name = Column(String(120), default="Anonymous")
    device_id = Column(String(120), index=True, default="unknown")
    phone = Column(String(40), nullable=True)
    type = Column(String(40), nullable=False, default="other")
    description = Column(Text, default="")
    people_affected = Column(Integer, default=1)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    gps_accuracy_m = Column(Float, nullable=True)
    ip_latitude = Column(Float, nullable=True)
    ip_longitude = Column(Float, nullable=True)
    media_url = Column(String(500), nullable=True)

    # verification
    verification_status = Column(String(20), default="needs_review")  # verified | needs_review | suspicious | rejected
    trust_score = Column(Integer, default=50)
    verification_reasons = Column(Text, default="")  # newline separated
    duplicate_of = Column(Integer, nullable=True)
    cluster_id = Column(Integer, nullable=True, index=True)

    # triage
    priority = Column(String(10), default="medium")  # critical | high | medium | low
    status = Column(String(20), default="pending")   # pending | assigned | in_progress | resolved | rejected
    created_at = Column(DateTime, default=utcnow)

    # Firestore bridge / mobile app metadata
    reported_at = Column(DateTime, nullable=True)
    imported_at = Column(DateTime, default=utcnow)
    original_type = Column(String(80), nullable=True)
    severity = Column(String(20), nullable=True)
    injured_count = Column(Integer, default=0)
    trapped_count = Column(Integer, default=0)
    required_assistance = Column(Text, default="[]")  # JSON list of strings
    address = Column(String(300), nullable=True)
    location_source = Column(String(20), nullable=True)
    stale = Column(Boolean, default=False)
    is_simulated = Column(Boolean, default=False)

    assignments = relationship("Assignment", back_populates="incident")
    ai_assessments = relationship("AIAssessment", back_populates="incident", order_by="AIAssessment.id")


class RescueTeam(Base):
    __tablename__ = "rescue_teams"
    id = Column(Integer, primary_key=True)
    name = Column(String(120), nullable=False)
    capability = Column(String(40), nullable=False)  # flood | medical | fire | evacuation | general
    capacity = Column(Integer, default=6)
    available = Column(Boolean, default=True)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    assignments = relationship("Assignment", back_populates="team")


class Assignment(Base):
    __tablename__ = "assignments"
    id = Column(Integer, primary_key=True)
    incident_id = Column(Integer, ForeignKey("incidents.id"))
    team_id = Column(Integer, ForeignKey("rescue_teams.id"))
    assigned_at = Column(DateTime, default=utcnow)
    status = Column(String(20), default="assigned")  # assigned | en_route | done
    incident = relationship("Incident", back_populates="assignments")
    team = relationship("RescueTeam", back_populates="assignments")


class Shelter(Base):
    __tablename__ = "shelters"
    id = Column(Integer, primary_key=True)
    name = Column(String(120), nullable=False)
    capacity = Column(Integer, default=100)
    available_capacity = Column(Integer, default=100)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)


class StatusHistory(Base):
    __tablename__ = "status_history"
    id = Column(Integer, primary_key=True)
    incident_id = Column(Integer, ForeignKey("incidents.id"))
    action = Column(String(40), default="status_change")
    old_status = Column(String(20))
    new_status = Column(String(20))
    actor_name = Column(String(120), default="System")
    note = Column(String(300), default="")
    updated_at = Column(DateTime, default=utcnow)


class VolunteerOffer(Base):
    __tablename__ = "volunteer_offers"
    id = Column(Integer, primary_key=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    resource_type = Column(String(40), nullable=False)  # boat | vehicle | food | water | medicine | shelter | other
    description = Column(String(300), default="")
    quantity = Column(Integer, default=1)
    available = Column(Boolean, default=True)
    created_at = Column(DateTime, default=utcnow)
    user = relationship("User")


class VolunteerTask(Base):
    __tablename__ = "volunteer_tasks"
    id = Column(Integer, primary_key=True)
    title = Column(String(160), nullable=False)
    description = Column(Text, default="")
    location = Column(String(160), default="Pollachi")
    status = Column(String(20), default="open")  # open | accepted | completed
    accepted_by_user_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    created_at = Column(DateTime, default=utcnow)
    accepted_by = relationship("User")


class AIAssessment(Base):
    __tablename__ = "ai_assessments"
    id = Column(Integer, primary_key=True)
    incident_id = Column(Integer, ForeignKey("incidents.id"), nullable=False, index=True)
    category = Column(String(40), nullable=False)
    suggested_priority = Column(String(20), nullable=False)
    required_resources = Column(Text, default="[]")  # JSON list
    reason = Column(Text, default="")
    is_possible_duplicate = Column(Boolean, default=False)
    possible_duplicate_of = Column(Integer, nullable=True)
    created_at = Column(DateTime, default=utcnow)
    incident = relationship("Incident", back_populates="ai_assessments")


class Hospital(Base):
    __tablename__ = "hospitals"
    id = Column(Integer, primary_key=True)
    name = Column(String(120), nullable=False)
    beds_total = Column(Integer, default=50)
    beds_available = Column(Integer, default=20)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)


class Resource(Base):
    __tablename__ = "resources"
    id = Column(Integer, primary_key=True)
    name = Column(String(120), nullable=False)
    category = Column(String(40), nullable=False)  # boat | ambulance | food | medicine | other
    quantity = Column(Integer, default=0)
    min_threshold = Column(Integer, default=5)
    unit = Column(String(30), default="units")
    location = Column(String(120), default="Pollachi Depot")
