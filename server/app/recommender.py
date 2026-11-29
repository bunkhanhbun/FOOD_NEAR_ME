import math
from collections import defaultdict
from datetime import datetime, timezone

from app.geo import haversine_km

VIEW_WEIGHT = 1.0
FAVORITE_WEIGHT = 3.0
HALF_LIFE_DAYS = 14.0  # a view loses half of its weight every 14 days

# Final score = weighted sum of five signals (weights add up to 1.0)
W_CATEGORY = 0.30
W_HASHTAG = 0.20
W_DISTANCE = 0.25
W_POPULAR = 0.15
W_RATING = 0.10


def _decay(created_at, now):
    if created_at is None:
        return 1.0
    age_days = max((now - created_at).total_seconds() / 86400, 0.0)
    return 0.5 ** (age_days / HALF_LIFE_DAYS)


def _normalise(weights):
    top = max(weights.values(), default=0.0)
    if top <= 0:
        return {}
    return {key: value / top for key, value in weights.items()}


def build_profile(events, favorite_ids, restaurants_by_id, now=None):
    """Learn the user's taste: (category_weights, hashtag_weights), each 0..1.

    - Views come from the events collection and fade over time.
    - Favorites come from the user's current favorite list, so unliking
      a restaurant removes its influence automatically.
    """
    now = now or datetime.now(timezone.utc)
    category_w = defaultdict(float)
    hashtag_w = defaultdict(float)

    def add(category, hashtags, weight):
        if category:
            category_w[category] += weight
        for tag in hashtags or []:
            hashtag_w[tag.lower()] += weight

    for event in events:
        if event.get("type") != "view":
            continue
        weight = VIEW_WEIGHT * _decay(event.get("created_at"), now)
        add(event.get("category"), event.get("hashtags"), weight)

    for restaurant_id in favorite_ids:
        restaurant = restaurants_by_id.get(restaurant_id)
        if restaurant:
            add(restaurant.get("category"), restaurant.get("hashtags"), FAVORITE_WEIGHT)

    return _normalise(category_w), _normalise(hashtag_w)


def recommend(restaurants, profile, lat, lng, radius_km, limit):
    category_w, hashtag_w = profile

    candidates = []
    for r in restaurants:
        if r.get("lat") is None or r.get("lng") is None:
            continue
        distance = haversine_km(lat, lng, r["lat"], r["lng"])
        if distance <= radius_km:
            candidates.append((r, distance))
    if not candidates:
        return []

    max_views = max((r.get("view_count") or 0) for r, _ in candidates)

    results = []
    for r, distance in candidates:
        category = r.get("category")
        tags = [t.lower() for t in (r.get("hashtags") or [])]
        matched_tags = [t for t in tags if t in hashtag_w]

        category_score = category_w.get(category, 0.0)
        hashtag_score = min(1.0, sum(hashtag_w[t] for t in matched_tags))
        distance_score = max(0.0, 1.0 - distance / radius_km)
        views = r.get("view_count") or 0
        popular_score = (
            math.log1p(views) / math.log1p(max_views) if max_views > 0 else 0.0
        )
        rating_score = min(max((r.get("rating") or 0) / 5.0, 0.0), 1.0)

        score = (
            W_CATEGORY * category_score
            + W_HASHTAG * hashtag_score
            + W_DISTANCE * distance_score
            + W_POPULAR * popular_score
            + W_RATING * rating_score
        )

        # Reason codes; the app turns them into Vietnamese text.
        reasons = []
        if category_score > 0:
            reasons.append("category:" + str(category))
        reasons += ["hashtag:" + t for t in matched_tags[:2]]
        if distance <= 1.0:
            reasons.append("near")
        if popular_score >= 0.7:
            reasons.append("popular")
        if rating_score >= 0.9:
            reasons.append("top_rated")

        item = dict(r)
        item["distance_km"] = round(distance, 3)
        item["score"] = round(score, 4)
        item["reasons"] = reasons
        results.append(item)

    results.sort(key=lambda item: item["score"], reverse=True)
    return results[:limit]
