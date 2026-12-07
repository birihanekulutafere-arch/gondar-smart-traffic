"""Authentication router."""

import logging
import traceback
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy.exc import SQLAlchemyError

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
    try:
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
        
    except HTTPException:
        raise
    except SQLAlchemyError as e:
        logger.error(f"Database error during registration: {str(e)}")
        logger.error(traceback.format_exc())
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Database error during registration. Please check server logs."
        )
    except Exception as e:
        logger.error(f"Unexpected error during registration: {str(e)}")
        logger.error(traceback.format_exc())
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Registration failed. Please check server logs."
        )


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    """Authenticate and return a JWT."""
    try:
        logger.info(f"Login attempt for username: {payload.username}")
        
        # Query user
        user = db.query(User).filter(User.username == payload.username).first()
        
        if not user:
            logger.warning(f"Login failed: user '{payload.username}' not found")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Incorrect username or password"
            )
        
        logger.info(f"User found: id={user.id}, username={user.username}, role={user.role}")
        
        # Verify password
        if not verify_password(payload.password, user.hashed_password):
            logger.warning(f"Login failed: incorrect password for user '{payload.username}'")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Incorrect username or password"
            )
        
        # Create token
        logger.info(f"Creating JWT token for user '{payload.username}'")
        token = create_token(user.id, user.username, user.role, user.plate_number)
        
        logger.info(f"Login successful for user '{payload.username}', role={user.role}")
        
        return TokenResponse(
            access_token=token,
            role=user.role,
            user_id=user.id,
            username=user.username,
            plate_number=user.plate_number
        )
        
    except HTTPException:
        # Re-raise HTTP exceptions without wrapping
        raise
    except SQLAlchemyError as e:
        logger.error(f"Database error during login for user '{payload.username}': {str(e)}")
        logger.error(f"SQLAlchemy error type: {type(e).__name__}")
        logger.error(traceback.format_exc())
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Database error during login. Please contact support."
        )
    except Exception as e:
        logger.error(f"Unexpected error during login for user '{payload.username}': {str(e)}")
        logger.error(f"Error type: {type(e).__name__}")
        logger.error(traceback.format_exc())
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Login failed due to server error. Please contact support."
        )
