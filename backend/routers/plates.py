"""Plates router: POST /api/scan-plate."""

from fastapi import APIRouter, Depends, HTTPException, UploadFile, status

import ai_service
from auth import require_role
from schemas import ScanResult

router = APIRouter()

_MAX_SIZE_BYTES = 10 * 1024 * 1024  # 10 MB

# Content types the endpoint explicitly accepts
_ALLOWED_CONTENT_TYPES = {
    "image/jpeg",
    "image/png",
    # Chrome / flutter_web may send these for blob-URL uploads
    "application/octet-stream",
    "binary/octet-stream",
}

# JPEG and PNG magic bytes for sniffing when content-type is unreliable
_JPEG_MAGIC = b"\xff\xd8"
_PNG_MAGIC = b"\x89PNG"


def _sniff_mime(data: bytes) -> str | None:
    """Return 'image/jpeg' or 'image/png' from magic bytes, or None."""
    if data[:2] == _JPEG_MAGIC:
        return "image/jpeg"
    if data[:4] == _PNG_MAGIC:
        return "image/png"
    return None


@router.post("/scan-plate", response_model=ScanResult)
async def scan_plate(
    file: UploadFile,
    _user: dict = Depends(require_role("Officer", "Admin")),
):
    """Accept a vehicle image and return the detected plate candidate with confidence."""
    # Read first so we can sniff bytes for content-type validation
    image_bytes = await file.read()

    # Validate size first
    if len(image_bytes) > _MAX_SIZE_BYTES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="File size exceeds the 10 MB limit.",
        )

    # Determine effective MIME type
    content_type = (file.content_type or "").lower().split(";")[0].strip()

    if content_type in ("image/jpeg", "image/png"):
        effective_mime = content_type
    elif content_type in _ALLOWED_CONTENT_TYPES:
        # Browser sent a generic type — sniff from bytes
        effective_mime = _sniff_mime(image_bytes)
        if effective_mime is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Unsupported file format. Only JPEG and PNG images are accepted.",
            )
    else:
        # Try sniffing anyway before rejecting
        effective_mime = _sniff_mime(image_bytes)
        if effective_mime is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=(
                    f"Unsupported file format '{content_type}'. "
                    "Only JPEG and PNG images are accepted."
                ),
            )

    # Delegate to AI service
    plate_candidate, confidence = ai_service.process_image(image_bytes)
    return ScanResult(plate_candidate=plate_candidate, confidence=confidence)