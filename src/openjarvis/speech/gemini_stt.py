"""Google Gemini speech-to-text backend (cloud).

Gemini models accept audio input directly, which makes them a practical
speech-to-text option for languages that Whisper handles poorly, such as
Uzbek. The model is asked to return a verbatim transcript plus the detected
language as JSON.

Requires ``GEMINI_API_KEY`` (or ``GOOGLE_API_KEY``) and the ``google-genai``
package (``uv sync --extra inference-google``).
"""

from __future__ import annotations

import json
import logging
import os
from typing import List, Optional

from openjarvis.core.registry import SpeechRegistry
from openjarvis.speech._stubs import SpeechBackend, TranscriptionResult

logger = logging.getLogger(__name__)

try:
    from google import genai
    from google.genai import types as genai_types
except ImportError:
    genai = None  # type: ignore[assignment]
    genai_types = None  # type: ignore[assignment]

# gemini-2.5-* is closed to API keys created after late 2026; flash-lite is
# fast, cheap and transcribes uz/ru/en well.
DEFAULT_MODEL = "gemini-3.5-flash-lite"

_MIME_TYPES = {
    "wav": "audio/wav",
    "mp3": "audio/mp3",
    "mpeg": "audio/mpeg",
    "mpga": "audio/mpeg",
    "m4a": "audio/mp4",
    "mp4": "audio/mp4",
    "aac": "audio/aac",
    "ogg": "audio/ogg",
    "oga": "audio/ogg",
    "flac": "audio/flac",
    "webm": "audio/webm",
    "aiff": "audio/aiff",
}

_LANGUAGE_NAMES = {"uz": "Uzbek", "ru": "Russian", "en": "English"}

_PROMPT = (
    "Transcribe this audio verbatim. The speaker most likely uses Uzbek, "
    "Russian or English, and may mix them. Write Uzbek in the Latin script. "
    "Do not translate, summarize or add anything. If there is no speech, "
    "return an empty transcript. Respond only with JSON of the form "
    '{"text": "<transcript>", "language": "<ISO 639-1 code>"}.'
)


def _mime_type(fmt: str) -> str:
    ext = fmt[1:] if fmt.startswith(".") else fmt
    return _MIME_TYPES.get(ext.lower(), f"audio/{ext.lower()}")


def _build_prompt(language: Optional[str], hotwords: Optional[str]) -> str:
    prompt = _PROMPT
    if language:
        name = _LANGUAGE_NAMES.get(language, language)
        prompt += f" The expected language is {name}."
    if hotwords:
        prompt += f" Words that may appear: {hotwords}."
    return prompt


def _parse_response(raw: str) -> tuple[str, Optional[str]]:
    """Return ``(text, language)`` from the model's reply.

    Falls back to treating the whole reply as the transcript when it is not
    the requested JSON object.
    """
    raw = (raw or "").strip()
    if raw.startswith("```"):
        raw = raw.strip("`")
        if raw.lower().startswith("json"):
            raw = raw[4:]
        raw = raw.strip()
    try:
        data = json.loads(raw)
    except (json.JSONDecodeError, ValueError):
        return raw, None
    if not isinstance(data, dict):
        return raw, None
    text = str(data.get("text") or "").strip()
    language = data.get("language") or None
    return text, (str(language).lower() if language else None)


@SpeechRegistry.register("gemini")
class GeminiSpeechBackend(SpeechBackend):
    """Cloud speech-to-text using Google Gemini audio understanding."""

    backend_id = "gemini"
    supports_hotwords = True

    def __init__(
        self,
        api_key: Optional[str] = None,
        model: Optional[str] = None,
    ) -> None:
        self._api_key = (
            api_key
            or os.environ.get("GEMINI_API_KEY", "")
            or os.environ.get("GOOGLE_API_KEY", "")
        )
        self._model = model or os.environ.get("GEMINI_STT_MODEL", DEFAULT_MODEL)
        self._client = None
        if self._api_key and genai is not None:
            self._client = genai.Client(api_key=self._api_key)

    def transcribe(
        self,
        audio: bytes,
        *,
        format: str = "wav",
        language: Optional[str] = None,
        hotwords: Optional[str] = None,
    ) -> TranscriptionResult:
        """Transcribe audio bytes with Gemini."""
        if self._client is None or genai_types is None:
            raise RuntimeError(
                "Gemini client not initialized (missing GEMINI_API_KEY or "
                "google-genai package?)"
            )

        audio_part = genai_types.Part.from_bytes(
            data=audio, mime_type=_mime_type(format)
        )
        config = genai_types.GenerateContentConfig(
            temperature=0.0,
            response_mime_type="application/json",
        )
        response = self._client.models.generate_content(
            model=self._model,
            contents=[_build_prompt(language, hotwords), audio_part],
            config=config,
        )
        text, detected = _parse_response(getattr(response, "text", "") or "")
        return TranscriptionResult(
            text=text,
            language=detected or language,
            confidence=None,
            duration_seconds=0.0,
            segments=[],
        )

    def health(self) -> bool:
        return self._client is not None and bool(self._api_key)

    def supported_formats(self) -> List[str]:
        return sorted(_MIME_TYPES)


__all__ = ["DEFAULT_MODEL", "GeminiSpeechBackend"]
