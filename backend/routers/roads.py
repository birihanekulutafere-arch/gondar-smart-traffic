"""Roads router: CRUD /api/roads."""

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from auth import get_current_user, require_role
from database import get_db
from models import Road
from schemas import RoadCreate, RoadResponse

router = APIRouter()


@router.post("/roads", response_model=RoadResponse, status_code=status.HTTP_200_OK)
def upsert_road(
    payload: RoadCreate,
    db: Session = Depends(get_db),
    _user: dict = Depends(require_role("Officer", "Admin")),
):
    """Create or update a road status record (upsert by route_name)."""
    now = datetime.now(tz=timezone.utc).replace(tzinfo=None)
    road = db.query(Road).filter(Road.route_name == payload.route_name).first()

    if road:
        road.road_status = payload.road_status
        road.gps_lat = payload.gps_lat
        road.gps_lon = payload.gps_lon
        road.description = payload.description
        road.last_updated = now
    else:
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
