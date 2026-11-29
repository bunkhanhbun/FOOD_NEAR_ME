from typing import Literal

from fastapi import APIRouter, Depends
from firebase_admin import firestore
from pydantic import BaseModel

from app.auth import get_current_user
from app.firebase import db

router = APIRouter(prefix="/events", tags=["events"])


class EventIn(BaseModel):
    restaurant_id: str
    type: Literal["view", "favorite", "unfavorite"]


@router.post("")
def create_event(body: EventIn, uid: str = Depends(get_current_user)):
    category = None
    hashtags = []
    doc = db.collection("restaurants").document(body.restaurant_id).get()
    if doc.exists:
        data = doc.to_dict()
        category = data.get("category")
        hashtags = data.get("hashtags", []) or []

    db.collection("events").add(
        {
            "user_id": uid,
            "restaurant_id": body.restaurant_id,
            "type": body.type,
            "category": category,
            "hashtags": hashtags,
            "created_at": firestore.SERVER_TIMESTAMP,
        }
    )
    return {"ok": True}
