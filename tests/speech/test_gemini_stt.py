"""Tests for the Google Gemini speech-to-text backend."""

from __future__ import annotations

from unittest.mock import MagicMock, patch

import pytest

from openjarvis.core.registry import SpeechRegistry
from openjarvis.speech import gemini_stt
from openjarvis.speech._stubs import TranscriptionResult
from openjarvis.speech.gemini_stt import GeminiSpeechBackend


@pytest.fixture(autouse=True)
def _register_gemini():
    """Re-register after any registry clear."""
    if not SpeechRegistry.contains("gemini"):
        SpeechRegistry.register_value("gemini", GeminiSpeechBackend)


def _backend_with(response_text: str):
    client = MagicMock()
    client.models.generate_content.return_value = MagicMock(text=response_text)
    fake_genai = MagicMock()
    fake_genai.Client.return_value = client
    fake_types = MagicMock()
    with (
        patch.object(gemini_stt, "genai", fake_genai),
        patch.object(gemini_stt, "genai_types", fake_types),
    ):
        backend = GeminiSpeechBackend(api_key="test-key")
    return backend, client, fake_types


def test_registers():
    assert SpeechRegistry.contains("gemini")


def test_transcribes_uzbek_json_reply():
    backend, client, fake_types = _backend_with(
        '{"text": "Salom, Jarvis! Bugun havo qanday?", "language": "UZ"}'
    )
    with patch.object(gemini_stt, "genai_types", fake_types):
        result = backend.transcribe(b"audio", format="webm", hotwords="Jarvis")

    assert isinstance(result, TranscriptionResult)
    assert result.text == "Salom, Jarvis! Bugun havo qanday?"
    assert result.language == "uz"

    fake_types.Part.from_bytes.assert_called_once_with(
        data=b"audio", mime_type="audio/webm"
    )
    kwargs = client.models.generate_content.call_args.kwargs
    assert kwargs["model"] == gemini_stt.DEFAULT_MODEL
    prompt = kwargs["contents"][0]
    assert "Jarvis" in prompt
    assert "Latin script" in prompt


def test_language_hint_and_plain_text_fallback():
    backend, client, fake_types = _backend_with("Привет, как дела?")
    with patch.object(gemini_stt, "genai_types", fake_types):
        result = backend.transcribe(b"audio", format=".wav", language="ru")

    assert result.text == "Привет, как дела?"
    assert result.language == "ru"
    assert "Russian" in client.models.generate_content.call_args.kwargs["contents"][0]
    fake_types.Part.from_bytes.assert_called_once_with(
        data=b"audio", mime_type="audio/wav"
    )


def test_parses_fenced_json():
    text, lang = gemini_stt._parse_response(
        '```json\n{"text": "Hello there", "language": "en"}\n```'
    )
    assert (text, lang) == ("Hello there", "en")


def test_empty_transcript():
    assert gemini_stt._parse_response('{"text": "", "language": null}') == ("", None)


def test_health_without_key(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    monkeypatch.delenv("GOOGLE_API_KEY", raising=False)
    backend = GeminiSpeechBackend()
    assert backend.health() is False
    with pytest.raises(RuntimeError):
        backend.transcribe(b"audio")


def test_supported_formats_include_browser_recording():
    backend = GeminiSpeechBackend.__new__(GeminiSpeechBackend)
    formats = backend.supported_formats()
    assert "webm" in formats and "wav" in formats


def test_discovery_creates_gemini_backend(monkeypatch):
    from openjarvis.core.config import JarvisConfig
    from openjarvis.speech import _discovery

    assert "gemini" in _discovery.DISCOVERY_ORDER
    monkeypatch.setenv("GEMINI_API_KEY", "test-key")
    with patch.object(gemini_stt, "genai", MagicMock()):
        backend = _discovery._create_backend("gemini", JarvisConfig())
    assert isinstance(backend, GeminiSpeechBackend)

    monkeypatch.delenv("GEMINI_API_KEY")
    monkeypatch.delenv("GOOGLE_API_KEY", raising=False)
    assert _discovery._create_backend("gemini", JarvisConfig()) is None
