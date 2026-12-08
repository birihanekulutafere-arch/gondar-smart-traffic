"""Roads router: CRUD /api/roads with notification broadcasting."""

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from auth import get_current_user, require_role
from database import get_db
from models import Road
from schemas import RoadCreate, RoadResponse
from services.notification_service import create_notifications_for_road_incident

router = APIRouter()

# Road statuses that trigger alerts to all drivers
ALERT_STATUSES = {"Accident", "Closed", "Construction"}


@router.post("/roads", response_model=RoadResponse, status_code=status.HTTP_200_OK)
def upsert_road(
    payload: RoadCreate,
    db: Session = Depends(get_db),
    _user: dict = Depends(require_role("Officer", "Admin")),
):
    """
    Create or update a road status record (upsert by route_name).
    
    Automatically broadcasts notifications to all drivers if status is
    Accident, Closed, or Construction.
    """
    now = datetime.now(tz=timezone.utc).replace(tzinfo=None)
    road = db.query(Road).filter(Road.route_name == payload.route_name).first()
    
    is_new_incident = False
    old_status = road.road_status if road else None

    if road:
        # Check if status changed to an alert status
        if (payload.road_status in ALERT_STATUSES and 
            road.road_status != payload.road_status):
            is_new_incident = True
        
        road.road_status = payload.road_status
        road.gps_lat = payload.gps_lat
        road.gps_lon = payload.gps_lon
        road.description = payload.description
        road.last_updated = now
    else:
        # New road with alert status
        if payload.road_status in ALERT_STATUSES:
            is_new_incident = True
        
        road = Road(
            route_name=payload.route_name,
            road_status=payload.road_status,
            gps_lat=payload.gps_lat,
            gps_lon=payload.gps_lon,
            description=payload.description,
            last_updated=now,
        )
        db.add(road)

    db.commit()
    db.refresh(road)
    
    # Broadcast notification to all drivers if incident detected
    if is_new_incident:
        try:
            notifications = create_notifications_for_road_incident(
                db, 
                road,
                description=payload.description
            )
            if notifications:
                print(
                    f"✓ Broadcast {len(notifications)} road incident notifications "
                    f"for route={road.route_name}, status={road.road_status}"
                )
        except Exception as e:
            # Log error but don't fail the road update
            print(
                f"⚠ Notification broadcast failed for route={road.route_name}: {e}"
            )
    
    return road


@router.get("/roads", response_model=list[RoadResponse])
def list_roads(
    db: Session = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """Return all road status records. Requires any valid JWT."""
    return db.query(Road).all()


@router.get("/roads/{route_id}", response_model=RoadResponse)
def get_road(
    route_id: int,
    db: Session = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """Return a single road status record by ID. Requires any valid JWT."""
    road = db.query(Road).filter(Road.id == route_id).first()
    if not road:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Road not found.")
    return road
