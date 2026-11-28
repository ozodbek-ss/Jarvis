"""Google Gemini TTS backend — natural speech in Uzbek, Russian and English.

Uses the same ``GEMINI_API_KEY`` (or ``GOOGLE_API_KEY``) as the Gemini chat
and speech-to-text backends. Gemini TTS models are tried in order until one
answers, because model availability differs between API keys and changes over
time: a model that returns 404 (unknown) or 429 (no quota) is skipped for the
rest of the session.

Output differs by model: newer models return ``audio/wav``; older ones return
raw 16-bit PCM (``audio/L16;rate=24000``), which is wrapped in a WAV header
here so callers always get WAV bytes.
"""

from __future__ import annotations

import io
import logging
import os
import re
import threading
import wave
from typing import Any, List, Optional

from openjarvis.core.registry import TTSRegistry
from openjarvis.speech.tts import TTSBackend, TTSResult

logger = logging.getLogger(__name__)

# Fastest first. Override with GEMINI_TTS_MODEL (comma-separated list).
DEFAULT_MODELS = (
    "gemini-3.8-flash-lite-tts",
    "gemini-3.8-flash-tts",
    "gemini-3.1-flash-tts-preview",
    "gemini-2.5-flash-preview-tts",
)
DEFAULT_VOICE = "Kore"

# Prebuilt Gemini voices (all are multilingual).
_VOICES = [
    "Kore",
    "Charon",
    "Puck",
    "Fenrir",
    "Aoede",
    "Leda",
    "Orus",
    "Zephyr",
]

_RATE_RE = re.compile(r"rate=(\d+)")


def _api_key() -> str:
    return os.environ.get("GEMINI_API_KEY") or os.environ.get("GOOGLE_API_KEY") or ""


def _pcm_to_wav(pcm: bytes, sample_rate: int) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm)
    return buf.getvalue()


def _wav_rate(wav_bytes: bytes, default: int) -> int:
    try:
        with wave.open(io.BytesIO(wav_bytes), "rb") as wf:
            return wf.getframerate()
    except Exception:
        return default


def audio_to_wav(data: bytes, mime_type: str) -> tuple[bytes, int]:
    """Return ``(wav_bytes, sample_rate)`` for Gemini inline audio data."""
    mime = (mime_type or "").lower()
    match = _RATE_RE.search(mime)
    rate = int(match.group(1)) if match else 24000
    if data[:4] == b"RIFF" or "wav" in mime:
        return data, _wav_rate(data, rate)
    # audio/L16 (raw little-endian 16-bit PCM, mono)
    return _pcm_to_wav(data, rate), rate


def _status_code(exc: Exception) -> Optional[int]:
    for attr in ("code", "status_code"):
        value = getattr(exc, attr, None)
        if isinstance(value, int):
            return value
    match = re.match(r"\s*(\d{3})\b", str(exc))
    return int(match.group(1)) if match else None


@TTSRegistry.register("gemini_tts")
class GeminiTTSBackend(TTSBackend):
    """Gemini text-to-speech via ``google-genai``."""

    backend_id = "gemini_tts"

    def __init__(
        self,
        *,
        api_key: str = "",
        models: Optional[List[str]] = None,
        client: Any = None,
    ) -> None:
        self._api_key = api_key or _api_key()
        env_models = [
            m.strip() for m in os.environ.get("GEMINI_TTS_MODEL", "").split(",")
        ]
        self._models = list(models or [m for m in env_models if m] or DEFAULT_MODELS)
        self._client = client
        self._dead: set[str] = set()
        self._lock = threading.Lock()

    def _get_client(self) -> Any:
        if self._client is None:
            from google import genai

            self._client = genai.Client(api_key=self._api_key)
        return self._client

    def synthesize(
        self,
        text: str,
        *,
        voice_id: str = "",
        speed: float = 1.0,
        output_format: str = "wav",
    ) -> TTSResult:
        if not self._api_key:
            raise RuntimeError("GEMINI_API_KEY not set")
        from google.genai import types

        voice = voice_id or DEFAULT_VOICE
        config = types.GenerateContentConfig(
            response_modalities=["AUDIO"],
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name=voice)
                )
            ),
        )
        client = self._get_client()
        last_error: Optional[Exception] = None
        for model in self._models:
            if model in self._dead:
                continue
            try:
                response = client.models.generate_content(
                    model=model, contents=text, config=config
                )
                part = response.candidates[0].content.parts[0]
                inline = part.inline_data
                wav, rate = audio_to_wav(inline.data, inline.mime_type or "")
                return TTSResult(
                    audio=wav,
                    format="wav",
                    voice_id=voice,
                    sample_rate=rate,
                    metadata={"backend": "gemini_tts", "model": model},
                )
            except Exception as exc:  # noqa: BLE001 - try the next model
                last_error = exc
                if _status_code(exc) in (400, 403, 404, 429):
                    with self._lock:
                        self._dead.add(model)
                logger.debug("Gemini TTS model %s failed: %s", model, exc)
        raise RuntimeError(f"No Gemini TTS model answered: {last_error}")

    def available_voices(self) -> List[str]:
        return list(_VOICES)

    def health(self) -> bool:
        if not self._api_key:
            return False
        try:
            import google.genai  # noqa: F401
        except ImportError:
            return False
        return True


__all__ = ["DEFAULT_MODELS", "DEFAULT_VOICE", "GeminiTTSBackend", "audio_to_wav"]
