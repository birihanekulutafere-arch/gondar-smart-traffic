"""Gondar Smart Traffic - FastAPI application entry point."""

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from database import init_db
from firebase_config import initialize_firebase
from routers import auth as auth_router
from routers import fines as fines_router
from routers import plates as plates_router
from routers import roads as roads_router
from routers import admin as admin_router
from routers import notifications as notifications_router


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan: initialise DB on startup, clean up on shutdown."""
    init_db()
    initialize_firebase()
    yield


app = FastAPI(
    title="Gondar Smart Traffic API",
    version="1.0.0",
    lifespan=lifespan,
)

# ---------------------------------------------------------------------------
# CORS — allow Flutter mobile app, web client, and local development
# ---------------------------------------------------------------------------
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost",
        "http://localhost:8080",
        "http://localhost:5000",
        "http://localhost:3000",
        "https://gondar-smart-traffic.onrender.com",
        "*",  # Allow all origins for mobile apps (tighten in production if needed)
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Register routers
app.include_router(auth_router.router, prefix="/api/auth", tags=["auth"])
app.include_router(plates_router.router, prefix="/api", tags=["plates"])
app.include_router(fines_router.router, prefix="/api", tags=["fines"])
app.include_router(roads_router.router, prefix="/api", tags=["roads"])
app.include_router(admin_router.router, prefix="/api/admin", tags=["admin"])
app.include_router(notifications_router.router, prefix="/api", tags=["notifications"])


@app.get("/")
def root():
    """Root endpoint - API status."""
    return {"message": "Gondar Smart Traffic API is running."}


@app.get("/health")
def health():
    """Health check endpoint for Render and monitoring."""
    return {"status": "healthy", "service": "Gondar Smart Traffic API"}


