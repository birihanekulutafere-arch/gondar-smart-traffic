"""Tests for GET /api/roads and GET /api/roads/{route_id} — task 8.2.

Requirements verified: 7.1, 7.2, 7.3, 7.4
"""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

# ---------------------------------------------------------------------------
# In-memory SQLite engine — no MySQL required.
# Use a file-based SQLite URL with check_same_thread=False so the same
# connection is shared across the test session and the TestClient threads.
# ---------------------------------------------------------------------------
SQLITE_URL = "sqlite:///./test_roads.db"

engine = create_engine(SQLITE_URL, connect_args={"check_same_thread": False})
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


# ---------------------------------------------------------------------------
# App setup: override DB and authentication dependencies
# ---------------------------------------------------------------------------

from database import get_db  # noqa: E402
from main import app  # noqa: E402
from auth import get_current_user  # noqa: E402
from models import Road  # noqa: E402
import models  # noqa: E402  — ensures all ORM classes are registered on Base
from database import Base  # noqa: E402
from datetime import datetime  # noqa: E402


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


def _make_auth_override(role: str, plate_number: str | None = None):
    def _dep():
        return {
            "sub": "1",
            "username": "testuser",
            "role": role,
            "plate_number": plate_number,
        }

    return _dep


app.dependency_overrides[get_db] = override_get_db


@pytest.fixture(autouse=True)
def reset_db():
    """Create all tables against the SQLite engine, run the test, then drop."""
    # Bind creation explicitly to the SQLite test engine so MySQL is never touched.
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)


@pytest.fixture()
def seeded_db():
    """Populate the roads table with two test records and return their IDs."""
    db = TestingSessionLocal()
    roads = [
        Road(
            route_name="Piassa-Arada",
            road_status="Open",
            gps_lat=12.6080,
            gps_lon=37.4680,
            last_updated=datetime.utcnow(),
        ),
        Road(
            route_name="Maraki-UoG",
            road_status="Accident",
            gps_lat=12.5950,
            gps_lon=37.4600,
            last_updated=datetime.utcnow(),
        ),
    ]
    db.add_all(roads)
    db.commit()
    for r in roads:
        db.refresh(r)
    ids = [r.id for r in roads]
    db.close()
    return ids


# ---------------------------------------------------------------------------
# Helper: build a client authenticated as a given role
# ---------------------------------------------------------------------------

def client_for(role: str, plate_number: str | None = None) -> TestClient:
    app.dependency_overrides[get_current_user] = _make_auth_override(role, plate_number)
    return TestClient(app)


# ===========================================================================
# Tests for GET /api/roads  (Requirement 7.1)
# ===========================================================================


class TestListRoads:
    def test_officer_gets_all_roads(self, seeded_db):
        """Requirement 7.1 — Officer can list all roads."""
        client = client_for("Officer")
        resp = client.get("/api/roads")
        assert resp.status_code == 200
        data = resp.json()
        assert len(data) == 2

    def test_driver_gets_all_roads(self, seeded_db):
        """Requirement 7.1 — Driver can also list all roads."""
        client = client_for("Driver", plate_number="AA12345")
        resp = client.get("/api/roads")
        assert resp.status_code == 200
        assert len(resp.json()) == 2

    def test_admin_gets_all_roads(self, seeded_db):
        """Requirement 7.1 — Admin can list all roads."""
        client = client_for("Admin")
        resp = client.get("/api/roads")
        assert resp.status_code == 200
        assert len(resp.json()) == 2

    def test_empty_table_returns_empty_list(self):
        """Requirement 7.1 — Returns empty list when no roads exist."""
        client = client_for("Officer")
        resp = client.get("/api/roads")
        assert resp.status_code == 200
        assert resp.json() == []

    def test_unauthenticated_returns_401(self):
        """Requirement 7.4 — No token → 401."""
        # Remove the override so the real dependency (which rejects missing tokens) fires.
        app.dependency_overrides.pop(get_current_user, None)
        client = TestClient(app)
        resp = client.get("/api/roads")
        assert resp.status_code == 401
        # Restore override for subsequent tests
        app.dependency_overrides[get_current_user] = _make_auth_override("Officer")

    def test_response_fields_present(self, seeded_db):
        """Requirement 7.1 — Each record contains all required fields."""
        client = client_for("Officer")
        resp = client.get("/api/roads")
        for road in resp.json():
            assert "id" in road
            assert "route_name" in road
            assert "road_status" in road
            assert "gps_lat" in road
            assert "gps_lon" in road
            assert "last_updated" in road
            assert "has_alert" in road


# ===========================================================================
# Tests for GET /api/roads/{route_id}  (Requirements 7.2, 7.3, 7.4)
# ===========================================================================


class TestGetRoadById:
    def test_officer_gets_existing_road(self, seeded_db):
        """Requirement 7.2 — Fetching a known ID returns the record."""
        road_id = seeded_db[0]
        client = client_for("Officer")
        resp = client.get(f"/api/roads/{road_id}")
        assert resp.status_code == 200
        data = resp.json()
        assert data["id"] == road_id
        assert data["route_name"] == "Piassa-Arada"

    def test_driver_gets_existing_road(self, seeded_db):
        """Requirement 7.2 — Driver role can fetch a road by ID."""
        road_id = seeded_db[1]
        client = client_for("Driver", plate_number="AA12345")
        resp = client.get(f"/api/roads/{road_id}")
        assert resp.status_code == 200
        assert resp.json()["route_name"] == "Maraki-UoG"

    def test_admin_gets_existing_road(self, seeded_db):
        """Requirement 7.2 — Admin role can fetch a road by ID."""
        road_id = seeded_db[0]
        client = client_for("Admin")
        resp = client.get(f"/api/roads/{road_id}")
        assert resp.status_code == 200

    def test_not_found_returns_404(self, seeded_db):
        """Requirement 7.2 — Non-existent ID → 404 with 'Road not found'."""
        client = client_for("Officer")
        resp = client.get("/api/roads/99999")
        assert resp.status_code == 404
        assert resp.json()["detail"] == "Road not found."

    def test_unauthenticated_returns_401(self, seeded_db):
        """Requirement 7.4 — No token → 401 for road-by-ID endpoint."""
        app.dependency_overrides.pop(get_current_user, None)
        client = TestClient(app)
        road_id = seeded_db[0]
        resp = client.get(f"/api/roads/{road_id}")
        assert resp.status_code == 401
        app.dependency_overrides[get_current_user] = _make_auth_override("Officer")


# ===========================================================================
# Tests for has_alert computed field  (Requirement 7.3)
# ===========================================================================


class TestHasAlert:
    @pytest.mark.parametrize(
        "road_status,expected_alert",
        [
            ("Accident", True),
            ("Closed", True),
            ("Construction", True),
            ("Open", False),
            ("Congested", False),
        ],
    )
    def test_has_alert_matches_status(self, road_status: str, expected_alert: bool):
        """Requirement 7.3 — has_alert is true iff status is Accident/Closed/Construction."""
        db = TestingSessionLocal()
        road = Road(
            route_name="Test Route",
            road_status=road_status,
            gps_lat=12.60,
            gps_lon=37.47,
            last_updated=datetime.utcnow(),
        )
        db.add(road)
        db.commit()
        db.refresh(road)
        road_id = road.id
        db.close()

        client = client_for("Officer")
        resp = client.get(f"/api/roads/{road_id}")
        assert resp.status_code == 200
        assert resp.json()["has_alert"] is expected_alert

    def test_list_roads_includes_has_alert(self):
        """Requirement 7.3 — has_alert is present in list response too."""
        db = TestingSessionLocal()
        road = Road(
            route_name="Alert Road",
            road_status="Accident",
            gps_lat=12.60,
            gps_lon=37.47,
            last_updated=datetime.utcnow(),
        )
        db.add(road)
        db.commit()
        db.close()

        client = client_for("Driver", plate_number="AA12345")
        resp = client.get("/api/roads")
        assert resp.status_code == 200
        records = resp.json()
        assert len(records) == 1
        assert records[0]["has_alert"] is True
