"""Admin router - protected endpoints for admin users only."""

import logging
from datetime import datetime, timedelta
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy import func, case

from auth import hash_password, require_admin
from database import get_db
from models import User, Fine, Road, Notification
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


@router.get("/statistics")
def get_statistics(
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_admin())
):
    """
    Get system statistics for admin dashboard.
    
    Returns:
    - User counts by role
    - Fine statistics (total, paid, unpaid, revenue)
    - Road status counts
    - Notification statistics
    - Recent activity metrics
    """
    logger.info(f"Admin '{current_user.get('username')}' fetching statistics")
    
    # User statistics
    user_counts = db.query(
        User.role,
        func.count(User.id).label('count')
    ).group_by(User.role).all()
    
    users_by_role = {role: count for role, count in user_counts}
    total_users = sum(users_by_role.values())
    
    # Fine statistics
    total_fines = db.query(func.count(Fine.id)).scalar() or 0
    paid_fines = db.query(func.count(Fine.id)).filter(Fine.payment_status == "Paid").scalar() or 0
    unpaid_fines = total_fines - paid_fines
    
    total_revenue = db.query(func.sum(Fine.amount_etb)).filter(Fine.payment_status == "Paid").scalar() or 0
    pending_revenue = db.query(func.sum(Fine.amount_etb)).filter(Fine.payment_status == "Unpaid").scalar() or 0
    
    # Fines by violation type
    fines_by_type = db.query(
        Fine.violation_type,
        func.count(Fine.id).label('count')
    ).group_by(Fine.violation_type).all()
    
    violation_distribution = {str(vtype): count for vtype, count in fines_by_type}
    
    # Road statistics
    road_counts = db.query(
        Road.road_status,
        func.count(Road.id).label('count')
    ).group_by(Road.road_status).all()
    
    roads_by_status = {str(status): count for status, count in road_counts}
    total_roads = sum(roads_by_status.values())
    
    # Notification statistics
    total_notifications = db.query(func.count(Notification.id)).scalar() or 0
    unread_notifications = db.query(func.count(Notification.id)).filter(
        Notification.read_status == "Unread"
    ).scalar() or 0
    
    # Recent activity (last 7 days)
    seven_days_ago = datetime.utcnow() - timedelta(days=7)
    recent_fines = db.query(func.count(Fine.id)).filter(Fine.issued_at >= seven_days_ago).scalar() or 0
    recent_users = db.query(func.count(User.id)).filter(User.created_at >= seven_days_ago).scalar() or 0
    
    # Last 30 days revenue trend
    thirty_days_ago = datetime.utcnow() - timedelta(days=30)
    monthly_revenue = db.query(func.sum(Fine.amount_etb)).filter(
        Fine.payment_status == "Paid",
        Fine.paid_at >= thirty_days_ago
    ).scalar() or 0
    
    return {
        "users": {
            "total": total_users,
            "by_role": {
                "drivers": users_by_role.get("Driver", 0),
                "officers": users_by_role.get("Officer", 0),
                "admins": users_by_role.get("Admin", 0),
            },
            "recent_registrations": recent_users,
        },
        "fines": {
            "total": total_fines,
            "paid": paid_fines,
            "unpaid": unpaid_fines,
            "payment_rate": round((paid_fines / total_fines * 100) if total_fines > 0 else 0, 1),
            "recent_issued": recent_fines,
        },
        "revenue": {
            "total_collected": float(total_revenue),
            "pending": float(pending_revenue),
            "monthly": float(monthly_revenue),
        },
        "violations": violation_distribution,
        "roads": {
            "total": total_roads,
            "by_status": roads_by_status,
        },
        "notifications": {
            "total": total_notifications,
            "unread": unread_notifications,
            "read_rate": round(((total_notifications - unread_notifications) / total_notifications * 100) if total_notifications > 0 else 0, 1),
        },
    }


@router.get("/users", response_model=List[UserResponse])
def list_users(
    role: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_admin())
):
    """
    List all users (Admin-only).
    
    Optional query parameter:
    - role: Filter by role (Driver, Officer, Admin)
    """
    logger.info(f"Admin '{current_user.get('username')}' listing users (filter: {role})")
    
    query = db.query(User)
    
    if role:
        if role not in ["Driver", "Officer", "Admin"]:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Invalid role filter: {role}"
            )
        query = query.filter(User.role == role)
    
    users = query.order_by(User.created_at.desc()).all()
    
    return users


@router.put("/users/{user_id}/role")
def update_user_role(
    user_id: int,
    new_role: str,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_admin())
):
    """
    Update a user's role (Admin-only).
    
    Body: { "role": "Driver" | "Officer" | "Admin" }
    """
    if new_role not in ["Driver", "Officer", "Admin"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid role: {new_role}. Must be Driver, Officer, or Admin."
        )
    
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User with ID {user_id} not found"
        )
    
    # Prevent changing birihanekulu's role
    if user.username == "birihanekulu":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Cannot modify the super-admin account (birihanekulu)"
        )
    
    old_role = user.role
    user.role = new_role
    
    db.commit()
    db.refresh(user)
    
    logger.info(
        f"Admin '{current_user.get('username')}' changed user '{user.username}' "
        f"role from {old_role} to {new_role}"
    )
    
    return {
        "message": f"User role updated from {old_role} to {new_role}",
        "user": {
            "id": user.id,
            "username": user.username,
            "role": user.role,
        }
    }


@router.delete("/users/{user_id}")
def delete_user(
    user_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(require_admin())
):
    """
    Delete a user account (Admin-only).
    
    Prevents deletion of birihanekulu (super-admin).
    """
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"User with ID {user_id} not found"
        )
    
    # Prevent deleting birihanekulu
    if user.username == "birihanekulu":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Cannot delete the super-admin account (birihanekulu)"
        )
    
    # Prevent admin from deleting themselves
    if user.id == current_user.get("sub"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot delete your own account"
        )
    
    username = user.username
    role = user.role
    
    db.delete(user)
    db.commit()
    
    logger.info(
        f"Admin '{current_user.get('username')}' deleted user '{username}' "
        f"(ID: {user_id}, Role: {role})"
    )
    
    return {
        "message": f"User '{username}' deleted successfully",
        "deleted_user": {
            "id": user_id,
            "username": username,
            "role": role,
        }
    }