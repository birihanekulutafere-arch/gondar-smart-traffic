"""SQLAlchemy ORM models for the Gondar Smart Traffic database."""

from datetime import datetime

from sqlalchemy import Column, DateTime, Enum, ForeignKey, Integer, Numeric, String

from database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    username = Column(String(50), unique=True, nullable=False)
    hashed_password = Column(String(255), nullable=False)
    role = Column(Enum("Officer", "Driver", "Admin"), nullable=False)
    # Only Driver accounts carry a plate; NULL for Officer and Admin.
    plate_number = Column(String(20), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)


class Fine(Base):
    __tablename__ = "fines"

    id = Column(Integer, primary_key=True, index=True)
    plate_number = Column(String(20), nullable=False, index=True)
    violation_type = Column(
        Enum(
            "Speeding",
            "Red_Light",
            "No_Seatbelt",
            "Wrong_Way",
            "Illegal_Parking",
            "Phone_Use",
        ),
        nullable=False,
    )
    amount_etb = Column(Numeric(10, 2), nullable=False)
    gps_lat = Column(Numeric(9, 6), nullable=False)
    gps_lon = Column(Numeric(9, 6), nullable=False)
    issued_at = Column(DateTime, nullable=False, default=datetime.utcnow)
    payment_status = Column(Enum("Unpaid", "Paid"), nullable=False, default="Unpaid")
    paid_at = Column(DateTime, nullable=True)
    # Optional reference to the Officer/Admin who issued the fine.
    issued_by_user_id = Column(
        Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )


class Road(Base):
    __tablename__ = "roads"

    id = Column(Integer, primary_key=True, index=True)
    route_name = Column(String(100), unique=True, nullable=False)
    road_status = Column(
        Enum("Open", "Congested", "Closed", "Accident", "Construction"),
        nullable=False,
        default="Open",
    )
    gps_lat = Column(Numeric(9, 6), nullable=False)
    gps_lon = Column(Numeric(9, 6), nullable=False)
    description = Column(String(500), nullable=True)
    last_updated = Column(DateTime, nullable=False, default=datetime.utcnow)
    # has_alert is derived at serialization time (road_status in {Accident,Closed,Construction})
    # and is NOT stored as a database column.
