"""Admin router - protected endpoints for admin users only."""

import logging
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from auth import hash_password, require_admin
from database import get_db
from models import User
from schemas import OfficerCreate, UserResponse

router = APIRouter()
logger = logging.getLogger(__name__)


@router.post("/officers", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
def create_officer(
    payload: OfficerCreate,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_admin())
):
    """
    Create a new Officer account (Admin-only endpoint).
    
    Only accessible to users with Admin role (including super-user 'birihanekulu').
    Returns HTTP 403 Forbidden to non-admin users.
    """
    # Log admin action for audit trail
    logger.info(
        f"Admin user '{current_user.get('username')}' (ID: {current_user.get('sub')}) "
        f"creating officer account: username='{payload.username}'"
    )
    
    # Check if username already exists
    existing = db.query(User).filter(User.username == payload.username).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Username '{payload.username}' is already registered"
        )
    
    # Create Officer account with metadata
    officer = User(
        username=payload.username,
        hashed_password=hash_password(payload.password),
        role="Officer",
        plate_number=None,  # Officers don't have plate numbers
        full_name=payload.full_name,
        badge_number=payload.badge_number,
        station=payload.station,
    )
    
    db.add(officer)
    db.commit()
    db.refresh(officer)
    
    logger.info(
        f"Officer account created: username='{officer.username}', "
        f"badge='{officer.badge_number}', station='{officer.station}'"
    )
    
    return officer
