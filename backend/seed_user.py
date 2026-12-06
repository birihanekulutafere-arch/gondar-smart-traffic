"""
Seed script: create user birihanekulu with password muler0969 (Admin role).
Run after MySQL is up: python seed_user.py
"""
import sys
import os
sys.path.insert(0, os.path.dirname(__file__))

from database import SessionLocal, init_db
from models import User
from auth import hash_password

def seed():
    init_db()
    db = SessionLocal()
    try:
        existing = db.query(User).filter(User.username == "birihanekulu").first()
        if existing:
            # Update password in case it changed
            existing.hashed_password = hash_password("muler0969")
            db.commit()
            print(f"Updated password for user: birihanekulu (role={existing.role})")
        else:
            user = User(
                username="birihanekulu",
                hashed_password=hash_password("muler0969"),
                role="Admin",
            )
            db.add(user)
            db.commit()
            db.refresh(user)
            print(f"Created user: birihanekulu (id={user.id}, role=Admin)")
    except Exception as e:
        db.rollback()
        print(f"ERROR: {e}")
        sys.exit(1)
    finally:
        db.close()

if __name__ == "__main__":
    seed()