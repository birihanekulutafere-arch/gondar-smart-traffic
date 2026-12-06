"""Pytest configuration: stub out heavy AI dependencies before app import."""

import sys
import types
from unittest.mock import MagicMock, patch

# ---------------------------------------------------------------------------
# Stub out ultralytics, easyocr, cv2, and numpy so that importing ai_service
# (which loads models at module level) does not hang or fail during testing.
# ---------------------------------------------------------------------------

for mod_name in ["ultralytics", "easyocr", "cv2"]:
    if mod_name not in sys.modules:
        sys.modules[mod_name] = MagicMock()

# Provide a minimal numpy stub if the real one is absent
if "numpy" not in sys.modules:
    sys.modules["numpy"] = MagicMock()

# Patch YOLO and easyocr.Reader before ai_service is imported so the
# module-level singletons are mocks rather than real loaded models.
_yolo_patch = patch("ultralytics.YOLO", return_value=MagicMock())
_ocr_patch = patch("easyocr.Reader", return_value=MagicMock())
_yolo_patch.start()
_ocr_patch.start()
