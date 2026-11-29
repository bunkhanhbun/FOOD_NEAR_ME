from fastapi import Header, HTTPException
from firebase_admin import auth as firebase_auth

import app.firebase  # make sure Firebase is initialised


def get_current_user(authorization: str = Header(default=None)) -> str:
    """Verify the Firebase ID token and return the user's uid."""
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing bearer token")
    token = authorization.split(" ", 1)[1]
    try:
        decoded = firebase_auth.verify_id_token(token, clock_skew_seconds=10)
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    return decoded["uid"]
