"""Tests for ``jarvis listen`` helpers."""

from __future__ import annotations

import io
import wave

import numpy as np

from openjarvis.cli.listen_cmd import (
    VOICE_STYLE,
    _now_context,
    build_messages,
    has_speech,
    is_stop_phrase,
    wait_for_wake_word,
)
from openjarvis.core.types import Role


def _wav(samples: np.ndarray) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(16000)
        wf.writeframes(samples.astype(np.int16).tobytes())
    return buf.getvalue()


def test_has_speech() -> None:
    assert has_speech(_wav(np.zeros(16000))) is False
    loud = (np.sin(np.arange(16000) / 5) * 5000).astype(np.int16)
    assert has_speech(_wav(loud)) is True
    assert has_speech(b"not a wav") is False


def test_stop_phrases() -> None:
    assert is_stop_phrase("Xayr!")
    assert is_stop_phrase("Пока.")
    assert not is_stop_phrase("Xayrli tong, Jarvis")


def test_now_context_format() -> None:
    ctx = _now_context()
    assert ctx.startswith("Current date and time:")
    assert ":" in ctx  # time separator present


def test_build_messages_keeps_recent_history() -> None:
    history = [(f"q{i}", f"a{i}") for i in range(10)]
    msgs = build_messages("You are JARVIS AI.", history, "salom")
    assert msgs[0].role == Role.SYSTEM
    assert msgs[0].content.startswith("You are JARVIS AI.")
    assert VOICE_STYLE in msgs[0].content
    assert "Current date and time:" in msgs[0].content
    assert msgs[1].content == "q4"  # only the last 6 turns
    assert msgs[-1].role == Role.USER and msgs[-1].content == "salom"
    assert len(msgs) == 1 + 6 * 2 + 1


class _Stream:
    def __init__(self, frames: int) -> None:
        self.frames = frames

    def __enter__(self):  # noqa: ANN204
        return self

    def __exit__(self, *exc):  # noqa: ANN002
        return False

    def read(self, n: int):  # noqa: ANN201
        self.frames -= 1
        return np.zeros((n, 1), dtype=np.int16), False


class _Detector:
    frame_length = 1280

    def __init__(self, fire_after: int) -> None:
        self.left = fire_after
        self.reset_called = False

    def process(self, frame) -> bool:  # noqa: ANN001
        assert frame.shape == (1280,)
        self.left -= 1
        return self.left == 0

    def reset(self) -> None:
        self.reset_called = True


def test_wait_for_wake_word_returns_on_detection() -> None:
    det = _Detector(fire_after=3)
    stream = _Stream(frames=10)
    wait_for_wake_word(det, stream_factory=lambda: stream)
    assert stream.frames == 7
    assert det.reset_called
