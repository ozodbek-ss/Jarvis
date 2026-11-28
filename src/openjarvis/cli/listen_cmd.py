"""``jarvis listen`` — hands-free voice conversation with a "Jarvis" wake word.

Loop: listen for the wake word (offline) -> record until silence ->
transcribe (``[speech] backend``, Gemini for JARVIS AI) -> answer with the
configured model -> speak the answer (``[speech] tts_backend``) -> wait a few
seconds for a follow-up question without the wake word -> back to sleep.
"""

from __future__ import annotations

import shutil
import subprocess
import sys
from datetime import datetime
from typing import Any, List, Optional

import click
from rich.console import Console

# Appended to the system prompt: answers are heard, not read.
VOICE_STYLE = (
    "You are talking by voice. Default language is Uzbek (Latin script). "
    "If the user speaks Russian or English, switch to that language for this "
    "turn; otherwise always reply in Uzbek. Keep answers short: one to three "
    "sentences unless the user asks for more. Do not use Markdown, lists, "
    "emoji, code blocks or URLs; write plain sentences that sound natural when "
    "read aloud."
)


def _now_context() -> str:
    """Current local date, time and timezone as a one-line string."""
    now = datetime.now().astimezone()
    return now.strftime("Current date and time: %A, %d %B %Y, %H:%M (%Z).")


STOP_PHRASES = {
    "stop",
    "goodbye",
    "xayr",
    "hayr",
    "to'xta",
    "toxta",
    "пока",
    "стоп",
    "до свидания",
}

_MAX_HISTORY_TURNS = 6
_CHIME = "/System/Library/Sounds/Tink.aiff"


def _chime() -> None:
    """Short 'I'm listening' sound (macOS); silent elsewhere."""
    afplay = shutil.which("afplay")
    if afplay and sys.platform == "darwin":
        subprocess.Popen(
            [afplay, _CHIME],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def is_stop_phrase(text: str) -> bool:
    cleaned = text.strip().lower().strip(".!?,;: ")
    return cleaned in STOP_PHRASES


def build_messages(
    system_prompt: str, history: List[tuple[str, str]], user_text: str
) -> list:
    """System prompt + recent turns + the new user message."""
    from openjarvis.core.types import Message, Role

    system = f"{system_prompt.strip()}\n\n{VOICE_STYLE}\n\n{_now_context()}".strip()
    messages = [Message(role=Role.SYSTEM, content=system)]
    for user, assistant in history[-_MAX_HISTORY_TURNS:]:
        messages.append(Message(role=Role.USER, content=user))
        messages.append(Message(role=Role.ASSISTANT, content=assistant))
    messages.append(Message(role=Role.USER, content=user_text))
    return messages


def wait_for_wake_word(detector: Any, *, stream_factory: Any = None) -> None:
    """Block until *detector* fires on live microphone audio."""
    import numpy as np

    if stream_factory is None:
        import sounddevice as sd

        def stream_factory() -> Any:
            return sd.InputStream(
                samplerate=16000,
                channels=1,
                dtype="int16",
                blocksize=detector.frame_length,
            )

    with stream_factory() as stream:
        while True:
            data, _overflowed = stream.read(detector.frame_length)
            frame = np.asarray(data, dtype=np.int16).reshape(-1)
            if detector.process(frame):
                detector.reset()
                return


def has_speech(wav_bytes: bytes, threshold: int = 500) -> bool:
    """True if any 1024-sample chunk of a 16-bit WAV is louder than *threshold*."""
    import io
    import wave

    from openjarvis.speech.voice_io import _rms

    try:
        with wave.open(io.BytesIO(wav_bytes), "rb") as wf:
            pcm = wf.readframes(wf.getnframes())
    except Exception:
        return False
    step = 2048  # 1024 int16 samples
    return any(_rms(pcm[i : i + step]) > threshold for i in range(0, len(pcm), step))


def _transcribe(session: Any, audio: bytes) -> str:
    backend = session.get_stt_backend()
    if backend is None:
        raise RuntimeError("No speech-to-text backend (set GEMINI_API_KEY)")
    result = backend.transcribe(
        audio, format="wav", language=session.get_stt_language()
    )
    return (result.text or "").strip()


class _Brain:
    """Thin wrapper around the SDK engine with a voice-tuned prompt."""

    def __init__(self, config: Any, model: Optional[str]) -> None:
        from openjarvis.sdk import Jarvis

        self._jarvis = Jarvis(config=config)
        self._config = config
        self._model = model or config.intelligence.default_model
        self._prompt = (
            config.agent.system_prompt or config.agent.default_system_prompt or ""
        )

    def answer(self, history: List[tuple[str, str]], text: str) -> str:
        self._jarvis._ensure_engine()
        result = self._jarvis._engine.generate(
            build_messages(self._prompt, history, text),
            model=self._model,
            temperature=self._config.intelligence.temperature,
            max_tokens=min(self._config.intelligence.max_tokens, 1024),
        )
        return (result.get("content") or "").strip()

    def close(self) -> None:
        close = getattr(self._jarvis, "close", None)
        if callable(close):
            close()


@click.command()
@click.option(
    "--wake-engine",
    type=click.Choice(["auto", "openwakeword", "porcupine"]),
    default=None,
    help="Wake-word engine (default: [speech] wake_word_engine).",
)
@click.option(
    "--threshold",
    type=float,
    default=None,
    help="openWakeWord sensitivity 0-1; lower wakes more easily (default 0.35).",
)
@click.option("-m", "--model", default=None, help="Model for answers.")
@click.option(
    "--no-follow-up",
    is_flag=True,
    default=False,
    help="Always require the wake word, even right after an answer.",
)
def listen(
    wake_engine: Optional[str],
    threshold: Optional[float],
    model: Optional[str],
    no_follow_up: bool,
) -> None:
    """Hands-free voice chat: say "Jarvis", then ask your question."""
    from openjarvis.cli._voice_chat import VoiceSession, _terminal_safe_text, speak
    from openjarvis.core.config import load_config
    from openjarvis.speech.voice_io import record_until_silence
    from openjarvis.speech.wake_word import create_detector

    console = Console()
    config = load_config()
    speech = config.speech
    engine_name = wake_engine or getattr(speech, "wake_word_engine", "auto")
    sensitivity = (
        threshold
        if threshold is not None
        else float(getattr(speech, "wake_word_threshold", 0.35))
    )

    try:
        detector = create_detector(engine_name, threshold=sensitivity)
    except Exception as exc:
        console.print(f"[red]Wake word unavailable: {_terminal_safe_text(exc)}[/red]")
        sys.exit(1)

    session = VoiceSession(config)
    session.warm_up()
    brain = _Brain(config, model)
    history: List[tuple[str, str]] = []
    follow_up = not no_follow_up

    phrase = '"Jarvis"' if detector.name == "porcupine" else '"Jarvis" / "Hey Jarvis"'
    console.print(
        f"[bold cyan]JARVIS AI tinglayapti.[/bold cyan] {phrase} deng, "
        'keyin savolingizni ayting. Chiqish: Ctrl+C yoki "xayr".'
    )

    try:
        while True:
            console.print("[dim]Kutyapman…[/dim]")
            wait_for_wake_word(detector)
            _chime()
            awaiting_follow_up = True
            while awaiting_follow_up:
                console.print("[cyan]Eshityapman…[/cyan]")
                try:
                    audio = record_until_silence(startup_silence_seconds=4.0)
                    text = _transcribe(session, audio) if has_speech(audio) else ""
                except Exception as exc:
                    console.print(f"[red]Xato: {_terminal_safe_text(exc)}[/red]")
                    break
                if not text:
                    break
                console.print(f"[bold]Siz:[/bold] {_terminal_safe_text(text)}")
                if is_stop_phrase(text):
                    speak("Xayr!", console, session)
                    return
                try:
                    reply = brain.answer(history, text)
                except Exception as exc:
                    console.print(
                        f"[red]Javob xatosi: {_terminal_safe_text(exc)}[/red]"
                    )
                    break
                history.append((text, reply))
                console.print(
                    f"[bold cyan]JARVIS:[/bold cyan] {_terminal_safe_text(reply)}"
                )
                if reply:
                    speak(reply, console, session)
                awaiting_follow_up = follow_up
    except KeyboardInterrupt:
        console.print("\n[dim]To'xtatildi.[/dim]")
    finally:
        detector.close()
        brain.close()


__all__ = [
    "_now_context",
    "build_messages",
    "has_speech",
    "is_stop_phrase",
    "listen",
    "wait_for_wake_word",
]
