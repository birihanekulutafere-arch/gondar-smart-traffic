"""Authentication helpers: password hashing, JWT creation/validation, role guards."""

import os
from datetime import datetime, timedelta, timezone
from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import ExpiredSignatureError, JWTError, jwt
from passlib.context import CryptContext

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

# SECURITY: Use environment variable in production
# Default key for local development only - MUST be changed in production
SECRET_KEY = os.getenv("JWT_SECRET_KEY", "gondar-traffic-secret-key-change-in-production")
ALGORITHM = os.getenv("JWT_ALGORITHM", "HS256")
ACCESS_TOKEN_EXPIRE_HOURS = 24

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/auth/login")

# ---------------------------------------------------------------------------
# Password utilities
# ---------------------------------------------------------------------------


def hash_password(plain: str) -> str:
    """Return a bcrypt hash of *plain*."""
    return pwd_context.hash(plain)


def verify_password(plain: str, hashed: str) -> bool:
    """Return True if *plain* matches *hashed*."""
    return pwd_context.verify(plain, hashed)


# ---------------------------------------------------------------------------
# JWT utilities
# ---------------------------------------------------------------------------


def create_token(user_id: int, username: str, role: str, plate_number: str | None = None) -> str:
    """Create and return a signed JWT with a 24-hour expiry."""
    expire = datetime.now(tz=timezone.utc) + timedelta(hours=ACCESS_TOKEN_EXPIRE_HOURS)
    payload = {
        "sub": str(user_id),
        "username": username,
        "role": role,
        "plate_number": plate_number,
        "exp": expire,
    }
    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)


def decode_token(token: str) -> dict:
    """Decode and validate *token*. Raises HTTP 401 on failure."""
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token is invalid or has expired",
        )
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token is invalid or has expired",
        )


# ---------------------------------------------------------------------------
# FastAPI dependencies
# ---------------------------------------------------------------------------


def get_current_user(token: Annotated[str, Depends(oauth2_scheme)]) -> dict:
    """Dependency: decode the Bearer token and return the payload dict."""
    return decode_token(token)


def require_role(*roles: str):
    """
    Return a FastAPI dependency that enforces the caller's role.

    Usage::

        @router.get("/admin-only")
        def admin_only(user=Depends(require_role("Admin"))):
            ...
    """

    def _dependency(current_user: Annotated[dict, Depends(get_current_user)]) -> dict:
        if current_user.get("role") not in roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Insufficient permissions",
            )
        return current_user

    return _dependency


def require_admin() -> callable:
    """
    Convenience dependency that enforces Admin role only.
    
    Usage::
    
        @router.post("/admin/officers")
        def create_officer(user=Depends(require_admin())):
            ...
    """
    return require_role("Admin")


def require_officer_or_admin() -> callable:
    """
    Convenience dependency that allows Officer or Admin roles.
    
    Usage::
    
        @router.post("/fines")
        def create_fine(user=Depends(require_officer_or_admin())):
            ...
    """
    return require_role("Officer", "Admin")
