"""Firebase Admin SDK initialization for push notifications."""

import json
import logging
import os
from typing import Optional

logger = logging.getLogger(__name__)

_firebase_initialized = False


def initialize_firebase() -> bool:
    """
    Initialize Firebase Admin SDK for FCM push notifications.
    
    Returns:
        True if Firebase was successfully initialized, False otherwise.
        
    Note:
        Firebase is optional. If FIREBASE_SERVICE_ACCOUNT_JSON environment variable
        is not set, the application will function without FCM push notifications
        (falling back to polling for notifications).
    """
    global _firebase_initialized
    
    if _firebase_initialized:
        logger.info("Firebase Admin SDK already initialized")
        return True
    
    firebase_creds_json = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")
    
    if not firebase_creds_json:
        logger.warning(
            "FIREBASE_SERVICE_ACCOUNT_JSON not configured. "
            "FCM push notifications disabled. Notifications will work via polling."
        )
        return False
    
    try:
        import firebase_admin
        from firebase_admin import credentials
        
        # Parse JSON credentials
        creds_dict = json.loads(firebase_creds_json)
        cred = credentials.Certificate(creds_dict)
        
        # Initialize Firebase Admin SDK
        firebase_admin.initialize_app(cred)
        
        _firebase_initialized = True
        logger.info("Firebase Admin SDK initialized successfully")
        return True
        
    except ImportError:
        logger.error(
            "firebase-admin package not installed. "
            "Install with: pip install firebase-admin"
        )
        return False
    except json.JSONDecodeError as e:
        logger.error(f"Invalid JSON in FIREBASE_SERVICE_ACCOUNT_JSON: {e}")
        return False
    except Exception as e:
        logger.error(f"Failed to initialize Firebase Admin SDK: {e}")
        return False


def is_firebase_initialized() -> bool:
    """Check if Firebase Admin SDK is initialized."""
    return _firebase_initialized
