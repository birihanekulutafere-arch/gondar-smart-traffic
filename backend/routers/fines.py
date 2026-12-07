"""Fines router: CRUD /api/fines."""

from datetime import datetime, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from auth import get_current_user, require_role
from database import get_db
from models import Fine, User
from schemas import FineCreate, FineResponse
from services.notification_service import create_notifications_for_fine

router = APIRouter()


def _resolve_driver_plate(current_user: dict, db) -> str | None:
    if current_user.get("role") != "Driver": return None
    token_plate = current_user.get("plate_number")
    if token_plate: return str(token_plate).strip().upper()
    user_id = current_user.get("sub")
    if user_id:
        u = db.query(User).filter(User.id == int(user_id)).first()
        if u and u.plate_number: return str(u.plate_number).strip().upper()
    return None


@router.post("/fines", response_model=FineResponse, status_code=status.HTTP_201_CREATED)
def create_fine(
    payload: FineCreate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_role("Officer", "Admin")),
):
    """
    Issue a new traffic fine.
    
    Automatically creates notifications for all drivers with the matching plate number.
    """
    issued_at = payload.issued_at or datetime.now(tz=timezone.utc).replace(tzinfo=None)
    fine = Fine(
        plate_number=payload.plate_number,
        violation_type=payload.violation_type,
        amount_etb=payload.amount_etb,
        gps_lat=payload.gps_lat,
        gps_lon=payload.gps_lon,
        issued_at=issued_at,
        payment_status="Unpaid",
        issued_by_user_id=int(current_user.get("sub", 0)) or None,
    )
    db.add(fine)
    db.commit()
    db.refresh(fine)
    
    # Create notifications for affected drivers
    try:
        notifications = create_notifications_for_fine(db, fine)
        if notifications:
            print(f"✓ Created {len(notifications)} notification(s) for fine_id={fine.id}")
    except Exception as e:
        # Log error but don't fail the fine creation
        print(f"⚠ Notification creation failed for fine_id={fine.id}: {e}")
    
    return fine


@router.get("/fines", response_model=list[FineResponse])
def list_fines(
    plate_number: Annotated[str | None, Query()] = None,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    List fines. Officers/Admins can list all; Drivers are restricted to their own plate.
    Optionally filter by ?plate_number=.
    """
    role = current_user.get("role")

    if plate_number is not None:
        # Drivers may only query their own plate (checked against the JWT claim)
        if role == "Driver":
            driver_plate = _resolve_driver_plate(current_user, db)
            if driver_plate is None:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Your account has no registered plate number."
                )
            if driver_plate != plate_number.strip().upper():
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Access denied: you can only view fines for your own plate number"
                )
        plate_number = plate_number.strip().upper()
        return db.query(Fine).filter(Fine.plate_number == plate_number).all()

    # No filter: Drivers must provide plate_number
    if role == "Driver":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Drivers must filter by plate_number",
        )
    return db.query(Fine).all()


@router.get("/fines/{fine_id}", response_model=FineResponse)
def get_fine(
    fine_id: int,
    db: Session = Depends(get_db),
    _user: dict = Depends(require_role("Officer", "Admin")),
):
    """Retrieve a single fine by ID (Officer/Admin only)."""
    fine = db.query(Fine).filter(Fine.id == fine_id).first()
    if not fine:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Fine not found")
    return fine


@router.post("/fines/{fine_id}/pay", response_model=FineResponse)
def pay_fine(
    fine_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Simulate payment of a fine."""
    fine = db.query(Fine).filter(Fine.id == fine_id).first()
    if not fine:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Fine not found")

    # Drivers may only pay fines for their own plate (checked against the JWT claim)
    if current_user.get("role") == "Driver":
        driver_plate = _resolve_driver_plate(current_user, db)
        fine_plate = str(fine.plate_number).strip().upper() if fine.plate_number else ""
        if driver_plate != fine_plate:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access denied: you can only pay fines for your own plate number"
            )

    if fine.payment_status == "Paid":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Fine is already paid",
        )

    fine.payment_status = "Paid"
    fine.paid_at = datetime.now(tz=timezone.utc)
    db.commit()
    db.refresh(fine)
    return fine
