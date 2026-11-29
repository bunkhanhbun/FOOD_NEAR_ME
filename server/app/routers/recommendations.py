from fastapi import APIRouter, Depends, Query
from google.cloud.firestore_v1.base_query import FieldFilter

from app.auth import get_current_user
from app.firebase import db
from app.recommender import build_profile, recommend

router = APIRouter(prefix="/recommendations", tags=["recommendations"])


def _load(uid):
    restaurants = []
    for doc in db.collection("restaurants").stream():
        data = doc.to_dict()
        data["id"] = doc.id
        restaurants.append(data)
    by_id = {r["id"]: r for r in restaurants}

    events = [
        e.to_dict()
        for e in db.collection("events")
        .where(filter=FieldFilter("user_id", "==", uid))
        .limit(500)
        .stream()
    ]

    user_doc = db.collection("users").document(uid).get()
    favorite_ids = []
    if user_doc.exists:
        raw = user_doc.to_dict().get("favorite_restaurants") or []
        favorite_ids = [i for i in raw if isinstance(i, str) and i]

    return restaurants, build_profile(events, favorite_ids, by_id)


@router.get("")
def recommendations(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    radius_km: float = Query(10.0, gt=0, le=20000),
    limit: int = Query(10, ge=1, le=50),
    uid: str = Depends(get_current_user),
):
    restaurants, profile = _load(uid)
    return recommend(restaurants, profile, lat, lng, radius_km, limit)


@router.get("/profile")
def my_profile(uid: str = Depends(get_current_user)):
    """What the system has learned about the current user (for debugging)."""
    _, (categories, hashtags) = _load(uid)
    return {"categories": categories, "hashtags": hashtags}
