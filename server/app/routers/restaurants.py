import unicodedata
from typing import Optional

from fastapi import APIRouter, HTTPException, Query

from app.firebase import db
from app.geo import haversine_km

router = APIRouter(prefix="/restaurants", tags=["restaurants"])


def _doc_to_dict(doc):
    data = doc.to_dict()
    data["id"] = doc.id
    return data


def _normalize(text):
    """Lowercase and strip Vietnamese accents so 'mi quang' matches 'Mi Quang'."""
    text = (text or "").lower().replace("\u0111", "d")
    text = unicodedata.normalize("NFD", text)
    return "".join(c for c in text if unicodedata.category(c) != "Mn")


def _searchable_text(r):
    parts = [
        r.get("name", ""),
        r.get("address", ""),
        r.get("category", ""),
        " ".join(r.get("hashtags", []) or []),
    ]
    for dish in r.get("featured_dishes", []) or []:
        parts.append(dish.get("name", ""))
        parts.append(dish.get("description", "") or "")
    return _normalize(" ".join(parts))


def _all_with_distance(lat, lng):
    items = []
    for doc in db.collection("restaurants").stream():
        r = _doc_to_dict(doc)
        if r.get("lat") is None or r.get("lng") is None:
            continue
        r["distance_km"] = round(haversine_km(lat, lng, r["lat"], r["lng"]), 3)
        items.append(r)
    return items


@router.get("/nearby")
def nearby(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    radius_km: float = Query(5.0, gt=0, le=20000),
    category: Optional[str] = None,
):
    results = [
        r
        for r in _all_with_distance(lat, lng)
        if r["distance_km"] <= radius_km
        and (not category or category == "all" or r.get("category") == category)
    ]
    results.sort(key=lambda r: r["distance_km"])
    return results


@router.get("/trending")
def trending(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    radius_km: float = Query(5.0, gt=0, le=100),
    limit: int = Query(10, ge=1, le=50),
):
    results = [r for r in _all_with_distance(lat, lng) if r["distance_km"] <= radius_km]
    results.sort(key=lambda r: (r.get("view_count", 0), r.get("rating", 0)), reverse=True)
    return results[:limit]


@router.get("/search")
def search(
    q: str = Query(..., min_length=1),
    lat: Optional[float] = Query(None, ge=-90, le=90),
    lng: Optional[float] = Query(None, ge=-180, le=180),
):
    keyword = _normalize(q).strip()
    results = []
    for doc in db.collection("restaurants").stream():
        r = _doc_to_dict(doc)
        if keyword not in _searchable_text(r):
            continue
        if lat is not None and lng is not None and r.get("lat") is not None and r.get("lng") is not None:
            r["distance_km"] = round(haversine_km(lat, lng, r["lat"], r["lng"]), 3)
        results.append(r)

    if lat is not None and lng is not None:
        results.sort(key=lambda r: r.get("distance_km", float("inf")))
    return results


@router.get("/{restaurant_id}")
def detail(restaurant_id: str):
    doc = db.collection("restaurants").document(restaurant_id).get()
    if not doc.exists:
        raise HTTPException(status_code=404, detail="Restaurant not found")
    return _doc_to_dict(doc)
