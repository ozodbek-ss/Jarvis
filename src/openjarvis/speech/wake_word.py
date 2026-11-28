"""Offline wake-word detection for JARVIS AI ("Jarvis").

Two engines, both running locally on the CPU (fine on an Intel MacBook Air):

* ``porcupine`` (Picovoice) — has a built-in ``jarvis`` keyword, so a plain
  "Jarvis" wakes it. Needs a free AccessKey in ``PICOVOICE_ACCESS_KEY`` and
  ``pip install pvporcupine``.
* ``openwakeword`` — free, no key. Its pretrained model is ``hey_jarvis``;
  with a lowered threshold it usually also fires on a plain "Jarvis".

``engine="auto"`` picks Porcupine when an AccessKey is set, otherwise
openWakeWord. Both consume 16 kHz mono int16 audio.
"""

from __future__ import annotations

import logging
import os
from abc import ABC, abstractmethod
from typing import Any

logger = logging.getLogger(__name__)

SAMPLE_RATE = 16000
DEFAULT_THRESHOLD = 0.35


class WakeWordDetector(ABC):
    """Feed fixed-size int16 frames; ``process`` returns True on the wake word."""

    name: str = ""
    frame_length: int = 1280  # samples per frame at 16 kHz

    @abstractmethod
    def process(self, frame: Any) -> bool:
        """Return True when the wake word ends in *frame* (int16 numpy array)."""

    def reset(self) -> None:  # noqa: B027 - optional hook
        """Clear internal state after a detection."""

    def close(self) -> None:  # noqa: B027 - optional hook
        """Release native resources."""


class OpenWakeWordDetector(WakeWordDetector):
    name = "openwakeword"
    frame_length = 1280  # 80 ms

    def __init__(
        self,
        *,
        model_name: str = "hey_jarvis",
        threshold: float = DEFAULT_THRESHOLD,
        model: Any = None,
    ) -> None:
        self.model_name = model_name
        self.threshold = threshold
        if model is None:
            try:
                import openwakeword
                from openwakeword.model import Model
            except ImportError as exc:
                raise RuntimeError(
                    "openwakeword is not installed. Install the voice extra: "
                    "uv sync --extra jarvis-voice"
                ) from exc
            try:
                model = Model(wakeword_models=[model_name], inference_framework="onnx")
            except Exception:
                # First run: fetch the small pretrained models (~5 MB).
                openwakeword.utils.download_models([model_name])
                model = Model(wakeword_models=[model_name], inference_framework="onnx")
        self._model = model
        self.last_score = 0.0

    def process(self, frame: Any) -> bool:
        scores = self._model.predict(frame)
        score = 0.0
        for key, value in scores.items():
            if self.model_name in key:
                score = max(score, float(value))
        self.last_score = score
        return score >= self.threshold

    def reset(self) -> None:
        reset = getattr(self._model, "reset", None)
        if callable(reset):
            reset()


class PorcupineDetector(WakeWordDetector):
    name = "porcupine"

    def __init__(
        self,
        *,
        access_key: str,
        keyword: str = "jarvis",
        sensitivity: float = 0.6,
        handle: Any = None,
    ) -> None:
        if handle is None:
            try:
                import pvporcupine
            except ImportError as exc:
                raise RuntimeError(
                    "pvporcupine is not installed: uv pip install pvporcupine"
                ) from exc
            handle = pvporcupine.create(
                access_key=access_key,
                keywords=[keyword],
                sensitivities=[sensitivity],
            )
        self._handle = handle
        self.frame_length = int(getattr(handle, "frame_length", 512))

    def process(self, frame: Any) -> bool:
        return self._handle.process(frame) >= 0

    def close(self) -> None:
        delete = getattr(self._handle, "delete", None)
        if callable(delete):
            delete()


def create_detector(
    engine: str = "auto",
    *,
    threshold: float = DEFAULT_THRESHOLD,
    model_name: str = "hey_jarvis",
) -> WakeWordDetector:
    """Build the configured detector (see module docstring for ``auto``)."""
    access_key = os.environ.get("PICOVOICE_ACCESS_KEY", "").strip()
    engine = (engine or "auto").lower()
    if engine == "porcupine" or (engine == "auto" and access_key):
        if not access_key:
            raise RuntimeError("PICOVOICE_ACCESS_KEY is not set")
        try:
            return PorcupineDetector(access_key=access_key)
        except Exception as exc:
            if engine == "porcupine":
                raise
            logger.warning("Porcupine unavailable (%s); using openWakeWord", exc)
    return OpenWakeWordDetector(model_name=model_name, threshold=threshold)


__all__ = [
    "DEFAULT_THRESHOLD",
    "OpenWakeWordDetector",
    "PorcupineDetector",
    "SAMPLE_RATE",
    "WakeWordDetector",
    "create_detector",
]
