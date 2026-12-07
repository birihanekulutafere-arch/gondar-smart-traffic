"""Pydantic schemas for Gondar Smart Traffic."""

from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, computed_field, model_validator

PLATE_REGEX = r"^[A-Z]{2,3}\d{5}$"


# ============================================================================
# User & Authentication Schemas
# ============================================================================

class UserCreate(BaseModel):
    username: str
    password: str = Field(min_length=8)
    role: Literal["Officer", "Driver", "Admin"]
    plate_number: Optional[str] = None


class UserRegister(BaseModel):
    """Public self-registration schema - enforces Driver role only on backend."""
    username: str = Field(min_length=3, max_length=50)
    password: str = Field(min_length=8)
    plate_number: str = Field(description="Required for Driver accounts.")

    # Note: role field removed - backend enforces role='Driver' for all public registrations


class OfficerCreate(BaseModel):
    """Admin-only schema for creating officer accounts."""
    username: str = Field(min_length=3, max_length=50)
    password: str = Field(min_length=8, description="Temporary password for officer")
    full_name: str = Field(min_length=1, max_length=100)
    badge_number: Optional[str] = Field(default=None, max_length=50, description="Officer badge/ID number")
    station: Optional[str] = Field(default=None, max_length=100, description="Officer station/department")


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    username: str
    role: str
    plate_number: Optional[str]
    full_name: Optional[str] = None
    badge_number: Optional[str] = None
    station: Optional[str] = None
    created_at: datetime


class LoginRequest(BaseModel):
    username: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: str
    user_id: int
    username: str
    plate_number: Optional[str] = None


# ============================================================================
# Fine & Violation Schemas
# ============================================================================

ALERT_STATUSES = {"Accident", "Closed", "Construction"}


class FineCreate(BaseModel):
    plate_number: str = Field(pattern=PLATE_REGEX)
    violation_type: Literal["Speeding", "Red_Light", "No_Seatbelt", "Wrong_Way", "Illegal_Parking", "Phone_Use"]
    amount_etb: float = Field(gt=0, le=1_000_000)
    gps_lat: float = Field(ge=-90, le=90)
    gps_lon: float = Field(ge=-180, le=180)
    issued_at: Optional[datetime] = None


class FineResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    plate_number: str
    violation_type: str
    amount_etb: float
    gps_lat: float
    gps_lon: float
    payment_status: str
    issued_at: datetime
    paid_at: Optional[datetime]
    issued_by_user_id: Optional[int]


class DuplicateFineCheck(BaseModel):
    """Response indicating if a potential duplicate fine exists."""
    is_duplicate: bool
    message: str
    existing_fine_id: Optional[int] = None
    time_since_last: Optional[float] = Field(default=None, description="Hours since last similar fine")


# ============================================================================
# Road Status Schemas
# ============================================================================

class RoadCreate(BaseModel):
    route_name: str
    road_status: Literal["Open", "Congested", "Closed", "Accident", "Construction"]
    gps_lat: float = Field(ge=-90, le=90)
    gps_lon: float = Field(ge=-180, le=180)
    description: Optional[str] = Field(default=None, max_length=500)


class RoadResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    route_name: str
    road_status: str
    gps_lat: float
    gps_lon: float
    description: Optional[str]
    last_updated: datetime

    @computed_field
    @property
    def has_alert(self) -> bool:
        return self.road_status in ALERT_STATUSES


# ============================================================================
# Plate Scanning Schemas
# ============================================================================

class ScanResult(BaseModel):
    plate_candidate: str
    confidence: float = Field(ge=0.0, le=1.0, description="YOLOv8 detection confidence score")


# ============================================================================
# Notification Schemas
# ============================================================================

class NotificationResponse(BaseModel):
    """Schema for notification records."""
    model_config = ConfigDict(from_attributes=True)
    
    id: int
    recipient_user_id: int
    linked_fine_id: Optional[int]
    linked_plate: Optional[str]
    violation_summary: str
    gondar_location: str
    timestamp: datetime
    read_status: Literal["Unread", "Read"]


class NotificationMarkRead(BaseModel):
    """Request to mark notification as read."""
    notification_id: int


# ============================================================================
# FCM Device Token Schemas
# ============================================================================

class FCMTokenRequest(BaseModel):
    """Request to register or update FCM device token."""
    fcm_token: str = Field(min_length=1, max_length=255, description="Firebase Cloud Messaging device token")


class FCMTokenResponse(BaseModel):
    """Response after FCM token registration."""
    success: bool
    message: str


# ============================================================================
# Analytics & KPI Schemas
# ============================================================================

class TopViolation(BaseModel):
    """Individual violation type with count."""
    violation_type: str
    count: int
    percentage: float


class RecentActivity(BaseModel):
    """Recent fine/incident activity item."""
    id: int
    plate_number: str
    violation_type: str
    amount_etb: float
    issued_at: datetime
    payment_status: str


class KPIDashboard(BaseModel):
    """Executive KPI dashboard data."""
    total_fines: int = Field(description="Total number of fines issued")
    total_revenue: float = Field(description="Total revenue from all fines in ETB")
    pending_fines: int = Field(description="Count of unpaid fines")
    resolved_fines: int = Field(description="Count of paid fines")
    top_violations: list[TopViolation] = Field(description="Top 5 violation types by frequency")
    recent_activity: list[RecentActivity] = Field(description="Last 10 recent fines/incidents")
    cache_timestamp: Optional[datetime] = Field(default=None, description="When this data was cached")
