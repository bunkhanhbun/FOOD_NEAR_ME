from fastapi import FastAPI

from app.firebase import db
from app.routers import chat, events, recommendations, restaurants

app = FastAPI(title="FoodNearMe API")
app.include_router(restaurants.router)
app.include_router(events.router)
app.include_router(recommendations.router)
app.include_router(chat.router)


@app.get("/health")
def health():
    docs = db.collection("restaurants").limit(100).stream()
    return {"status": "ok", "restaurants_sample": len(list(docs))}