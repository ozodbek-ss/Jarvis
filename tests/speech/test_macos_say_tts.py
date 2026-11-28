"""Tests for the macOS ``say`` TTS backend."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

from openjarvis.speech import macos_say_tts
from openjarvis.speech.macos_say_tts import (
    MacOSSayTTSBackend,
    detect_language,
    voice_for_language,
)


@pytest.mark.parametrize(
    ("text", "lang"),
    [
        ("Привет, как дела?", "ru"),
        ("Salom! Men sizga qanday yordam bera olaman?", "uz"),
        ("Bugun havo yaxshi bo'ladi, rahmat.", "uz"),
        ("Hello, how can I help you today?", "en"),
        ("", "en"),
    ],
)
def test_detect_language(text: str, lang: str) -> None:
    assert detect_language(text) == lang


def test_voice_env_override(monkeypatch: pytest.MonkeyPatch) -> None:
    assert voice_for_language("ru") == "Milena"
    monkeypatch.setenv("JARVIS_SAY_VOICE_RU", "Yuri")
    assert voice_for_language("ru") == "Yuri"


def test_synthesize_calls_say_with_language_voice(monkeypatch) -> None:  # noqa: ANN001
    seen: dict = {}

    def fake_run(cmd, **kwargs):  # noqa: ANN001, ANN003
        seen["cmd"] = cmd
        out = Path(cmd[cmd.index("-o") + 1])
        out.write_bytes(b"RIFFfake")

    monkeypatch.setattr(macos_say_tts.subprocess, "run", fake_run)
    tts = MacOSSayTTSBackend(executable="/usr/bin/say")
    result = tts.synthesize("Привет, мир")
    assert seen["cmd"][seen["cmd"].index("-v") + 1] == "Milena"
    assert seen["cmd"][-1] == "Привет, мир"
    assert result.audio == b"RIFFfake"
    assert result.format == "wav"


def test_health_only_on_macos() -> None:
    tts = MacOSSayTTSBackend(executable="/usr/bin/say")
    assert tts.health() is (sys.platform == "darwin")
