"""Tests for the Gemini TTS backend (no network)."""

from __future__ import annotations

import io
import wave
from types import SimpleNamespace

import pytest

pytest.importorskip("google.genai")

from openjarvis.speech.gemini_tts import GeminiTTSBackend, audio_to_wav  # noqa: E402


def _response(data: bytes, mime: str):
    inline = SimpleNamespace(data=data, mime_type=mime)
    part = SimpleNamespace(inline_data=inline)
    return SimpleNamespace(
        candidates=[SimpleNamespace(content=SimpleNamespace(parts=[part]))]
    )


class _ApiError(Exception):
    def __init__(self, code: int) -> None:
        super().__init__(f"{code} error")
        self.code = code


class _Client:
    def __init__(self, outcomes: dict) -> None:
        self.outcomes = outcomes
        self.calls: list[str] = []
        self.models = self

    def generate_content(self, *, model, contents, config):  # noqa: ANN001
        self.calls.append(model)
        outcome = self.outcomes[model]
        if isinstance(outcome, Exception):
            raise outcome
        return outcome


def test_pcm_is_wrapped_in_wav_header() -> None:
    pcm = b"\x01\x00" * 2400
    wav, rate = audio_to_wav(pcm, "audio/L16;codec=pcm;rate=24000")
    assert rate == 24000
    with wave.open(io.BytesIO(wav)) as wf:
        assert wf.getframerate() == 24000
        assert wf.getnchannels() == 1
        assert wf.readframes(wf.getnframes()) == pcm


def test_wav_is_passed_through() -> None:
    wav, _ = audio_to_wav(b"\x01\x00" * 10, "audio/L16;rate=16000")
    again, rate = audio_to_wav(wav, "audio/wav")
    assert again == wav
    assert rate == 16000


def test_falls_back_to_next_model_and_skips_dead_ones() -> None:
    client = _Client(
        {
            "a": _ApiError(404),
            "b": _response(b"\x00\x00" * 100, "audio/l16; rate=24000; channels=1"),
        }
    )
    tts = GeminiTTSBackend(api_key="k", models=["a", "b"], client=client)

    result = tts.synthesize("Salom", voice_id="Kore")
    assert result.format == "wav"
    assert result.metadata["model"] == "b"
    assert result.audio[:4] == b"RIFF"

    tts.synthesize("Yana")
    assert client.calls == ["a", "b", "b"]  # 404 model is not retried


def test_raises_when_no_model_answers() -> None:
    client = _Client({"a": _ApiError(429)})
    tts = GeminiTTSBackend(api_key="k", models=["a"], client=client)
    with pytest.raises(RuntimeError, match="No Gemini TTS model"):
        tts.synthesize("Salom")


def test_health_needs_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    monkeypatch.delenv("GOOGLE_API_KEY", raising=False)
    assert GeminiTTSBackend().health() is False
    assert GeminiTTSBackend(api_key="k").health() is True
