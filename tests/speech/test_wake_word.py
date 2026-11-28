"""Tests for wake-word detectors (models mocked)."""

from __future__ import annotations

import pytest

from openjarvis.speech import wake_word
from openjarvis.speech.wake_word import (
    OpenWakeWordDetector,
    PorcupineDetector,
    create_detector,
)


class _Model:
    def __init__(self, scores: list[float]) -> None:
        self.scores = scores
        self.resets = 0

    def predict(self, frame):  # noqa: ANN001
        return {"hey_jarvis_v0.1": self.scores.pop(0)}

    def reset(self) -> None:
        self.resets += 1


def test_openwakeword_threshold() -> None:
    det = OpenWakeWordDetector(threshold=0.35, model=_Model([0.1, 0.4]))
    assert det.process(None) is False
    assert det.process(None) is True
    assert det.last_score == pytest.approx(0.4)
    det.reset()
    assert det._model.resets == 1


class _Handle:
    frame_length = 512

    def __init__(self) -> None:
        self.deleted = False

    def process(self, frame):  # noqa: ANN001
        return 0 if frame == "jarvis" else -1

    def delete(self) -> None:
        self.deleted = True


def test_porcupine_detector() -> None:
    det = PorcupineDetector(access_key="k", handle=_Handle())
    assert det.frame_length == 512
    assert det.process("noise") is False
    assert det.process("jarvis") is True
    det.close()
    assert det._handle.deleted


def test_auto_uses_openwakeword_without_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("PICOVOICE_ACCESS_KEY", raising=False)
    made = {}

    class Fake(OpenWakeWordDetector):
        def __init__(self, **kw):  # noqa: ANN003
            made.update(kw)

    monkeypatch.setattr(wake_word, "OpenWakeWordDetector", Fake)
    det = create_detector("auto", threshold=0.3)
    assert isinstance(det, Fake)
    assert made["threshold"] == 0.3


def test_auto_prefers_porcupine_with_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PICOVOICE_ACCESS_KEY", "k")

    class Fake(PorcupineDetector):
        def __init__(self, **kw):  # noqa: ANN003
            self.kw = kw

    monkeypatch.setattr(wake_word, "PorcupineDetector", Fake)
    det = create_detector("auto")
    assert isinstance(det, Fake)
    assert det.kw["access_key"] == "k"


def test_porcupine_requires_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("PICOVOICE_ACCESS_KEY", raising=False)
    with pytest.raises(RuntimeError, match="PICOVOICE_ACCESS_KEY"):
        create_detector("porcupine")
