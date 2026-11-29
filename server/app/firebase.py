import os

import firebase_admin
from firebase_admin import credentials, firestore

KEY_PATH = os.getenv("FIREBASE_KEY_PATH", "serviceAccountKey.json")

if not firebase_admin._apps:
    firebase_admin.initialize_app(credentials.Certificate(KEY_PATH))

db = firestore.client()
