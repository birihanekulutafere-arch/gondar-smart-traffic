"""SQLAlchemy engine, session factory, declarative base, and DB initialisation."""

import sys
import logging

from sqlalchemy import create_engine
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import declarative_base, sessionmaker

logger = logging.getLogger(__name__)

import os
from urllib.parse import quote_plus

def _resolve_database_url() -> str:
    env_url = os.getenv("DATABASE_URL")
    if env_url:
        if env_url.startswith("mysql://"):
            return env_url.replace("mysql://", "mysql+pymysql://", 1)
        return env_url
    db_host = os.getenv("DB_HOST")
    if db_host:
        db_port = os.getenv("DB_PORT", "3306")
        db_user = quote_plus(os.getenv("DB_USER", "root"))
        db_pass = quote_plus(os.getenv("DB_PASSWORD", ""))
        db_name = os.getenv("DB_NAME", "gondar_traffic_db")
        auth = f"{db_user}:{db_pass}@" if db_pass else f"{db_user}@"
        return f"mysql+pymysql://{auth}{db_host}:{db_port}/{db_name}"
    return "mysql+pymysql://root:@localhost:3306/gondar_traffic_db"

DATABASE_URL = _resolve_database_url()

# Configure SSL/TLS for cloud MySQL (TiDB Cloud, Aiven, etc.)
connect_args = {}
ssl_mode = os.getenv("DB_SSL_MODE", "PREFERRED")  # PREFERRED, REQUIRED, or DISABLED
ssl_ca = os.getenv("DB_SSL_CA")  # Path to CA certificate if needed

if ssl_mode.upper() != "DISABLED":
    ssl_config = {"ssl_mode": ssl_mode}
    if ssl_ca:
        ssl_config["ssl_ca"] = ssl_ca
    connect_args["ssl"] = ssl_config

engine = create_engine(
    DATABASE_URL, 
    pool_pre_ping=True,
    connect_args=connect_args
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


def get_db():
    """FastAPI dependency that yields a database session."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def _seed_roads():
    """Insert default Gondar route records if the roads table is empty."""
    # Import here to avoid circular imports at module load time.
    from models import Road  # noqa: PLC0415

    db = SessionLocal()
    try:
        if db.query(Road).count() == 0:
            default_routes = [
                Road(
                    route_name="Piassa-Arada",
                    road_status="Open",
                    gps_lat=12.6080,
                    gps_lon=37.4680,
                ),
                Road(
                    route_name="Maraki-UoG",
                    road_status="Open",
                    gps_lat=12.5950,
                    gps_lon=37.4600,
                ),
                Road(
                    route_name="Azezo-Airport",
                    road_status="Open",
                    gps_lat=12.5300,
                    gps_lon=37.4650,
                ),
                Road(
                    route_name="Fasil Ghebbi area",
                    road_status="Open",
                    gps_lat=12.6100,
                    gps_lon=37.4650,
                ),
            ]
            db.add_all(default_routes)
            db.commit()
            logger.info("Seeded %d default road routes.", len(default_routes))
        else:
            logger.info("Roads table already populated; skipping seed.")
    except SQLAlchemyError as exc:
        db.rollback()
        logger.error("Table 'roads': failed to seed default road routes: %s", exc)
        raise
    finally:
        db.close()


def init_db():
    """Create all tables and seed default data. Called from the lifespan hook."""
    try:
        # Import models so SQLAlchemy's metadata knows about every table.
        import models  # noqa: F401, PLC0415

        Base.metadata.create_all(bind=engine)
        logger.info("Database tables created (or already exist).")
    except SQLAlchemyError as exc:
        logger.error("Table 'all': failed to create database tables: %s", exc)
        sys.exit(1)

    try:
        _seed_roads()
    except SQLAlchemyError as exc:
        logger.error("Table 'roads': failed to seed road data: %s", exc)
        sys.exit(1)
