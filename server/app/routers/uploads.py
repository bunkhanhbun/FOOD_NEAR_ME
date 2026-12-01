import os
import uuid
from fastapi import APIRouter, File, Form, HTTPException, Request, UploadFile

router = APIRouter(prefix="/api/uploads", tags=["uploads"])

ALLOWED_TYPES = {"image/jpeg", "image/png", "image/webp", "image/jpg"}
ALLOWED_FOLDERS = {"reviews", "restaurants", "dishes","posts"}
MAX_SIZE_BYTES = 5 * 1024 * 1024  # 5MB


async def _save_image(request: Request, file: UploadFile, folder: str) -> str:
    if file.content_type not in ALLOWED_TYPES:
        raise HTTPException(status_code=400, detail="Chỉ hỗ trợ ảnh JPG, PNG, WEBP")

    content = await file.read()
    if len(content) > MAX_SIZE_BYTES:
        raise HTTPException(status_code=400, detail="Ảnh vượt quá 5MB")

    safe_folder = folder if folder in ALLOWED_FOLDERS else "reviews"
    ext = os.path.splitext(file.filename or "")[1].lower() or ".jpg"
    filename = f"{uuid.uuid4().hex}{ext}"

    save_dir = os.path.join("uploads", safe_folder)
    os.makedirs(save_dir, exist_ok=True)

    filepath = os.path.join(save_dir, filename)
    with open(filepath, "wb") as f:
        f.write(content)

    base_url = str(request.base_url).rstrip("/")
    return f"{base_url}/uploads/{safe_folder}/{filename}"


@router.post("/review-image")
async def upload_review_image(request: Request, file: UploadFile = File(...)):
    url = await _save_image(request, file, "reviews")
    return {"url": url}


@router.post("/image")
async def upload_general_image(
    request: Request,
    file: UploadFile = File(...),
    folder: str = Form("restaurants"),
):
    url = await _save_image(request, file, folder)
    return {"url": url}