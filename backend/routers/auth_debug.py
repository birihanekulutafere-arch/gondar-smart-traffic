"""
Enhanced login endpoint with detailed error logging for debugging HTTP 500 errors.
This replaces the current login function in backend/routers/auth.py
"""

import logging
import traceback
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy.exc import SQLAlchemyError

from auth import create_token, verify_password
from database import get_db
from models import User
from schemas import LoginRequest, TokenResponse

router = APIRouter()
logger = logging.getLogger(__name__)


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    """Authenticate and return a JWT with enhanced error logging."""
    try:
        # Step 1: Query user
        logger.info(f"Login attempt for username: {payload.username}")
        user = db.query(User).filter(User.username == payload.username).first()
        
        if not user:
            logger.warning(f"Login failed: user '{payload.username}' not found")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Incorrect username or password"
            )
        
        # Step 2: Log user details (without password)
        logger.info(f"User found: id={user.id}, username={user.username}, role={user.role}")
        
        # Step 3: Verify password
        logger.info("Verifying password...")
        password_valid = verify_password(payload.password, user.hashed_password)
        
        if not password_valid:
            logger.warning(f"Login failed: incorrect password for user '{payload.username}'")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Incorrect username or password"
            )
        
        # Step 4: Create token
        logger.info("Creating JWT token...")
        token = create_token(user.id, user.username, user.role, user.plate_number)
        
        # Step 5: Build response
        logger.info(f"Login successful for user '{payload.username}', role={user.role}")
        return TokenResponse(
            access_token=token,
            role=user.role,
            user_id=user.id,
            username=user.username,
            plate_number=user.plate_number
        )
        
    except HTTPException:
        # Re-raise HTTP exceptions (401) without wrapping
        raise
    except SQLAlchemyError as e:
        logger.error(f"Database error during login: {str(e)}")
        logger.error(traceback.format_exc())
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Database error: {str(e)}"
        )
    except Exception as e:
        logger.error(f"Unexpected error during login: {str(e)}")
        logger.error(traceback.format_exc())
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Internal server error: {str(e)}"
        )
