"""Pydantic schemas for Gondar Smart Traffic."""

from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, computed_field, model_validator

PLATE_REGEX = r"^[A-Z]{2,3}\d{5}$"


class UserCreate(BaseModel):
    username: str
    password: str = Field(min_length=8)
    role: Literal["Officer", "Driver", "Admin"]
    plate_number: Optional[str] = None


class UserRegister(BaseModel):
    """Public self-registration. Admin role excluded."""
    username: str = Field(min_length=3, max_length=50)
    password: str = Field(min_length=8)
    role: Literal["Officer", "Driver"]
    plate_number: Optional[str] = Field(default=None, description="Required for Driver accounts.")

    @model_validator(mode="after")
    def plate_required_for_driver(self):
        if self.role == "Driver" and not self.plate_number:
            raise ValueError("plate_number is required for Driver accounts")
        return self


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    username: str
    role: str
    plate_number: Optional[str]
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


class ScanResult(BaseModel):
    plate_candidate: str
    confidence: float = Field(ge=0.0, le=1.0)
