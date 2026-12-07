"""Authentication router."""

import logging
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from auth import create_token, hash_password, verify_password
from database import get_db
from models import User
from schemas import LoginRequest, TokenResponse, UserRegister, UserResponse

router = APIRouter()
logger = logging.getLogger(__name__)


@router.post("/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
def register(payload: UserRegister, db: Session = Depends(get_db)):
    """
    Create a new Driver account.
    
    SECURITY: Public registration ALWAYS creates Driver accounts only.
    Officer and Admin accounts must be created through the protected
    /api/admin/officers endpoint by authenticated admin users.
    """
    # Check if username already exists
    existing = db.query(User).filter(User.username == payload.username).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Username already registered"
        )
    
    # SECURITY ENFORCEMENT: Hardcode role='Driver' regardless of any input
    enforced_role = "Driver"
    
    # Security audit log: record if client attempted to submit a different role
    # (Note: UserRegister schema no longer has role field, so this is defensive)
    logger.info(
        f"Public registration for username='{payload.username}' - "
        f"enforced role='{enforced_role}'"
    )
    
    # Create Driver account
    user = User(
        username=payload.username,
        hashed_password=hash_password(payload.password),
        role=enforced_role,  # Always 'Driver' for public registration
        plate_number=payload.plate_number,
    )
    
    db.add(user)
    db.commit()
    db.refresh(user)
    
    # Verify role is correct before returning
    assert user.role == "Driver", f"Security violation: user.role={user.role}, expected Driver"
    
    return user


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    """Authenticate and return a JWT."""
    user = db.query(User).filter(User.username == payload.username).first()
    if not user or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect username or password"
        )
    token = create_token(user.id, user.username, user.role, user.plate_number)
    return TokenResponse(
        access_token=token,
        role=user.role,
        user_id=user.id,
        username=user.username,
        plate_number=user.plate_number
    )
