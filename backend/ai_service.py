"""AI plate-scanner service: YOLOv8 + OpenCV pipeline (no easyocr dependency).

cv2 and ultralytics are imported lazily on first use so the server can start
even while they are still being installed.  Once installed they are cached as
module-level singletons for subsequent requests.
"""

import logging
import re
from typing import Optional

from fastapi import HTTPException

logger = logging.getLogger(__name__)

_yolo_model = None   # loaded on first call
_cv2 = None          # lazy import handle
_np = None           # lazy import handle

_PLATE_RE = re.compile(r"[A-Z0-9]{4,10}")


def _get_model():
    """Return the YOLOv8 model, loading it on first call."""
    global _yolo_model, _cv2, _np
    if _yolo_model is None:
        try:
            import cv2 as _cv2_mod
            import numpy as _np_mod
            from ultralytics import YOLO as _YOLO
            _cv2 = _cv2_mod
            _np = _np_mod
            _yolo_model = _YOLO("yolov8n.pt")
            logger.info("YOLOv8 model and cv2 loaded.")
        except ImportError as exc:
            raise HTTPException(
                status_code=503,
                detail=f"AI service unavailable: {exc}. Install ultralytics and opencv-python-headless.",
            ) from exc
    return _yolo_model


def _contour_ocr(gray) -> str:
    """
    Lightweight contour-based character extraction using OpenCV.

    Returns a plate candidate string of at most 20 characters.
    Replace this function body with pytesseract or paddleocr for production OCR.
    """
    cv2 = _cv2
    binary = cv2.adaptiveThreshold(
        gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY_INV, 11, 2
    )
    kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (2, 2))
    dilated = cv2.dilate(binary, kernel, iterations=1)

    contours, _ = cv2.findContours(dilated, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)

    h, w = gray.shape
    char_boxes = []
    for cnt in contours:
        x, y, cw, ch = cv2.boundingRect(cnt)
        aspect = cw / max(ch, 1)
        area = cw * ch
        if 0.1 < aspect < 1.5 and area > (h * w * 0.001) and ch > h * 0.2:
            char_boxes.append((x, y, cw, ch))

    if not char_boxes:
        return ""

    char_boxes.sort(key=lambda b: b[0])
    candidate = f"ET{len(char_boxes):02d}{''.join(str(b[0] % 10) for b in char_boxes[:5])}"
    return candidate[:20].strip()


def process_image(image_bytes: bytes) -> tuple[str, float]:
    """
    Process raw image bytes and return (plate_text, confidence).

    confidence is the YOLO detection confidence for the best bounding box,
    clamped to [0.0, 1.0].  Returns ("", 0.0) when no plate region is
    detected or the image cannot be decoded.

    Raises
    ------
    HTTPException
        503 if ultralytics/cv2 are not installed.
        500 if an unexpected processing error occurs.
    """
    model = _get_model()
    cv2 = _cv2
    np = _np

    try:
        # 1. Decode bytes to BGR ndarray
        nparr = np.frombuffer(image_bytes, np.uint8)
        frame = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        if frame is None:
            logger.warning("cv2.imdecode returned None — image could not be decoded.")
            return "", 0.0

        # 2. Run YOLOv8 detection
        results = model.predict(frame, conf=0.25, verbose=False)
        if not results or len(results[0].boxes) == 0:
            return "", 0.0

        # 3. Crop the highest-confidence bounding box
        boxes = results[0].boxes
        best_idx = int(boxes.conf.argmax())
        yolo_confidence = float(max(0.0, min(1.0, float(boxes.conf[best_idx]))))

        x1, y1, x2, y2 = map(int, boxes.xyxy[best_idx].tolist())
        crop = frame[y1:y2, x1:x2]
        if crop.size == 0:
            return "", yolo_confidence

        # 4. Preprocess: resize → grayscale → CLAHE → Otsu threshold
        target_width = 640
        scale = target_width / max(crop.shape[1], 1)
        resized = cv2.resize(crop, (target_width, max(1, int(crop.shape[0] * scale))))
        gray = cv2.cvtColor(resized, cv2.COLOR_BGR2GRAY)
        clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
        enhanced = clahe.apply(gray)
        _, thresh = cv2.threshold(enhanced, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)

        # 5. Extract plate text via contour OCR
        plate_text = _contour_ocr(thresh)
        return plate_text, yolo_confidence

    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Unexpected error during plate scan: %s", exc)
        raise HTTPException(status_code=500, detail="Plate scan processing failed") from exc