import os
from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.firebase import db
from app.routers import chat, events, recommendations, restaurants, uploads

app = FastAPI(title="FoodNearMe API")

os.makedirs("uploads/reviews", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

app.include_router(restaurants.router)
app.include_router(events.router)
app.include_router(recommendations.router)
app.include_router(chat.router)
app.include_router(uploads.router)


@app.get("/health")
def health():
    docs = db.collection("restaurants").limit(100).stream()
    return {"status": "ok", "restaurants_sample": len(list(docs))}