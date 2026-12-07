"""Notification service for creating and sending driver notifications."""

import logging
from typing import List, Optional
from sqlalchemy.orm import Session

from models import User, Fine, Notification, DeviceToken

logger = logging.getLogger(__name__)


def get_location_description(lat: float, lon: float) -> str:
    """
    Format GPS coordinates as location description.
    
    For MVP, returns formatted coordinates. Can be enhanced with
    reverse geocoding API for actual Gondar street addresses.
    """
    return f"Gondar ({lat:.4f}, {lon:.4f})"


def create_notifications_for_fine(db: Session, fine: Fine) -> List[Notification]:
    """
    Create notification records for all drivers with the given plate number.
    
    Args:
        db: Database session
        fine: The fine record that triggered notifications
        
    Returns:
        List of created Notification records
    """
    # Find all drivers with matching plate number
    drivers = db.query(User).filter(
        User.role == "Driver",
        User.plate_number == fine.plate_number
    ).all()
    
    if not drivers:
        logger.warning(
            f"No drivers found with plate_number={fine.plate_number} "
            f"for fine_id={fine.id}"
        )
        return []
    
    notifications = []
    location_desc = get_location_description(float(fine.gps_lat), float(fine.gps_lon))
    
    for driver in drivers:
        notification = Notification(
            recipient_user_id=driver.id,
            linked_fine_id=fine.id,
            linked_plate=fine.plate_number,
            violation_summary=f"{fine.violation_type.replace('_', ' ')} - ETB {fine.amount_etb}",
            gondar_location=location_desc,
            read_status="Unread"
        )
        db.add(notification)
        notifications.append(notification)
        
        logger.info(
            f"Created notification for driver_id={driver.id} "
            f"(username={driver.username}) for fine_id={fine.id}"
        )
    
    db.commit()
    
    # Trigger FCM push notifications if configured
    for driver in drivers:
        try:
            send_fcm_notification(db, driver.id, fine)
        except Exception as e:
            logger.error(f"FCM push failed for driver_id={driver.id}: {e}")
            # Continue even if FCM fails - notification is still in database
    
    return notifications


def send_fcm_notification(db: Session, user_id: int, fine: Fine) -> bool:
    """
    Send FCM push notification to driver's registered devices.
    
    Args:
        db: Database session
        user_id: Driver user ID
        fine: Fine record for notification content
        
    Returns:
        True if at least one notification was sent successfully
    """
    from firebase_config import is_firebase_initialized
    
    if not is_firebase_initialized():
        logger.debug(f"Firebase not initialized - skipping FCM for user_id={user_id}")
        return False
    
    # Get all device tokens for this user
    device_tokens = db.query(DeviceToken).filter(
        DeviceToken.user_id == user_id
    ).all()
    
    if not device_tokens:
        logger.debug(f"No device tokens registered for user_id={user_id}")
        return False
    
    try:
        from firebase_admin import messaging
        
        location_desc = get_location_description(float(fine.gps_lat), float(fine.gps_lon))
        
        # Construct FCM message
        message_title = "New Traffic Violation"
        message_body = (
            f"{fine.violation_type.replace('_', ' ')} - "
            f"ETB {fine.amount_etb} at {location_desc}"
        )
        
        success_count = 0
        
        for device_token in device_tokens:
            try:
                message = messaging.Message(
                    notification=messaging.Notification(
                        title=message_title,
                        body=message_body,
                    ),
                    data={
                        "type": "fine_notification",
                        "fine_id": str(fine.id),
                        "plate_number": fine.plate_number,
                        "violation_type": fine.violation_type,
                        "amount_etb": str(fine.amount_etb),
                    },
                    token=device_token.token,
                )
                
                response = messaging.send(message)
                logger.info(
                    f"FCM sent successfully to user_id={user_id}, "
                    f"message_id={response}"
                )
                success_count += 1
                
            except messaging.UnregisteredError:
                # Token is invalid - remove it from database
                logger.warning(
                    f"Invalid FCM token for user_id={user_id}, "
                    f"removing token: {device_token.token[:20]}..."
                )
                db.delete(device_token)
                db.commit()
                
            except Exception as e:
                logger.error(
                    f"Failed to send FCM to token {device_token.token[:20]}...: {e}"
                )
        
        return success_count > 0
        
    except ImportError:
        logger.error("firebase_admin.messaging not available")
        return False
    except Exception as e:
        logger.error(f"Unexpected error in send_fcm_notification: {e}")
        return False
