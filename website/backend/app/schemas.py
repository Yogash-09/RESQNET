from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class SOSIn(BaseModel):
    """Payload the mobile app POSTs to /api/sos."""
    reporter_name: str = "Anonymous"
    device_id: str = Field(min_length=1, max_length=120)
    phone: Optional[str] = None
    type: str = "other"  # flood | medical | fire | evacuation | landslide | earthquake | other
    description: str = ""
    people_affected: int = Field(default=1, ge=1, le=10000)
    latitude: float
    longitude: float
    gps_accuracy_m: Optional[float] = None
    ip_latitude: Optional[float] = None
    ip_longitude: Optional[float] = None
    media_url: Optional[str] = None
    reported_at: Optional[datetime] = None
    original_type: Optional[str] = None
    severity: Optional[str] = None
    injured_count: Optional[int] = Field(default=0, ge=0, le=10000)
    trapped_count: Optional[int] = Field(default=0, ge=0, le=10000)
    required_assistance: Optional[list[str]] = None
    address: Optional[str] = None
    location_source: Optional[str] = None


class AIAssessmentOut(BaseModel):
    id: int
    incident_id: int
    category: str
    suggested_priority: str
    required_resources: list[str]
    reason: str
    is_possible_duplicate: bool
    possible_duplicate_of: Optional[int] = None
    created_at: datetime


class IncidentOut(BaseModel):
    id: int
    reporter_name: str
    device_id: str
    phone: Optional[str]
    type: str
    description: str
    people_affected: int
    latitude: float
    longitude: float
    gps_accuracy_m: Optional[float]
    media_url: Optional[str]
    verification_status: str
    trust_score: int
    verification_reasons: list[str]
    duplicate_of: Optional[int]
    cluster_id: Optional[int] = None
    report_count: int = 1
    total_reports: int = 1
    priority: str
    status: str
    created_at: datetime
    reported_at: Optional[datetime] = None
    imported_at: Optional[datetime] = None
    original_type: Optional[str] = None
    severity: Optional[str] = None
    injured_count: int = 0
    trapped_count: int = 0
    required_assistance: list[str] = []
    address: Optional[str] = None
    location_source: Optional[str] = None
    stale: bool = False
    is_simulated: bool = False
    severity_mismatch: bool = False
    assigned_team: Optional[str] = None
    assigned_team_id: Optional[int] = None
    assignment_status: Optional[str] = None
    ai_assessment: Optional[AIAssessmentOut] = None


class StatusUpdate(BaseModel):
    status: str  # pending | assigned | en_route | in_progress | resolved | rejected
    note: str = ""


class VerifyAction(BaseModel):
    action: str  # verify | reject
    note: str = ""


class AssignIn(BaseModel):
    incident_id: int
    team_id: int


class RegisterIn(BaseModel):
    name: str
    email: str
    password: str = Field(min_length=6)
    role: str = "volunteer"
    team_id: Optional[int] = None


class VolunteerOfferIn(BaseModel):
    resource_type: str = Field(min_length=1, max_length=40)
    description: str = ""
    quantity: int = Field(default=1, ge=1, le=10000)


class VolunteerOfferOut(BaseModel):
    id: int
    user_id: int
    volunteer_name: str
    resource_type: str
    description: str
    quantity: int
    available: bool
    created_at: datetime


class VolunteerTaskIn(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    description: str = ""
    location: str = "Pollachi"


class VolunteerTaskOut(BaseModel):
    id: int
    title: str
    description: str
    location: str
    status: str
    accepted_by_user_id: Optional[int] = None
    accepted_by_name: Optional[str] = None
    created_at: datetime


class TeamOut(BaseModel):
    id: int
    name: str
    capability: str
    capacity: int
    available: bool
    latitude: float
    longitude: float


class TeamLocationIn(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class ShelterOut(BaseModel):
    id: int
    name: str
    capacity: int
    available_capacity: int
    latitude: float
    longitude: float


class ShelterIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    capacity: int = Field(ge=1, le=100000)
    available_capacity: Optional[int] = Field(default=None, ge=0, le=100000)
    latitude: float
    longitude: float


class ShelterCheckInOut(BaseModel):
    count: int = Field(default=1, ge=1, le=1000)


class HospitalIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    beds_total: int = Field(ge=1, le=50000)
    beds_available: int = Field(ge=0, le=50000)
    latitude: float
    longitude: float


class HospitalOut(HospitalIn):
    id: int


class ResourceIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    category: str = "other"  # boat | ambulance | food | medicine | other
    quantity: int = Field(ge=0, le=1000000)
    min_threshold: int = Field(default=5, ge=0, le=1000000)
    unit: str = "units"
    location: str = "Pollachi Depot"


class ResourceOut(ResourceIn):
    id: int


class StatusHistoryOut(BaseModel):
    id: int
    incident_id: int
    action: str
    old_status: Optional[str] = None
    new_status: Optional[str] = None
    actor_name: str
    note: str
    updated_at: datetime
