"""Notifications router - driver notifications management."""

import logging
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from auth import get_current_user
from database import get_db
from models import Notification, DeviceToken
from schemas import NotificationResponse, FCMTokenRequest, FCMTokenResponse

router = APIRouter()
logger = logging.getLogger(__name__)


@router.get("/notifications", response_model=list[NotificationResponse])
def list_notifications(
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """
    Get all notifications for the current user, ordered by most recent first.
    """
    user_id = int(current_user.get("sub"))
    
    notifications = db.query(Notification).filter(
        Notification.recipient_user_id == user_id
    ).order_by(
        Notification.timestamp.desc()
    ).all()
    
    return notifications


@router.post("/notifications/{notification_id}/mark-read", response_model=NotificationResponse)
def mark_notification_read(
    notification_id: int,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """
    Mark a notification as read.
    
    Returns HTTP 403 if the notification doesn't belong to the current user.
    Returns HTTP 404 if the notification doesn't exist.
    """
    user_id = int(current_user.get("sub"))
    
    notification = db.query(Notification).filter(
        Notification.id == notification_id
    ).first()
    
    if not notification:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Notification {notification_id} not found"
        )
    
    # Verify ownership
    if notification.recipient_user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You can only mark your own notifications as read"
        )
    
    # Update status
    notification.read_status = "Read"
    db.commit()
    db.refresh(notification)
    
    logger.info(
        f"Notification {notification_id} marked as read by user_id={user_id}"
    )
    
    return notification


@router.post("/fcm/register-token", response_model=FCMTokenResponse)
def register_fcm_token(
    payload: FCMTokenRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """
    Register or update FCM device token for push notifications.
    
    If token already exists for this user, updates the timestamp.
    If token exists for a different user, transfers it to current user.
    """
    user_id = int(current_user.get("sub"))
    
    # Check if token already exists
    existing_token = db.query(DeviceToken).filter(
        DeviceToken.token == payload.fcm_token
    ).first()
    
    if existing_token:
        if existing_token.user_id == user_id:
            # Token already registered for this user - just update timestamp
            logger.info(f"Updated FCM token timestamp for user_id={user_id}")
        else:
            # Token was registered for different user - transfer it
            logger.info(
                f"Transferred FCM token from user_id={existing_token.user_id} "
                f"to user_id={user_id}"
            )
            existing_token.user_id = user_id
        
        db.commit()
        return FCMTokenResponse(
            success=True,
            message="FCM token updated successfully"
        )
    
    # Create new token record
    device_token = DeviceToken(
        user_id=user_id,
        token=payload.fcm_token
    )
    db.add(device_token)
    db.commit()
    
    logger.info(f"Registered new FCM token for user_id={user_id}")
    
    return FCMTokenResponse(
        success=True,
        message="FCM token registered successfully"
    )
