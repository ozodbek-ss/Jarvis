"""macOS ``say`` TTS backend — offline, free, built into every Mac.

Used by JARVIS AI as the always-available voice: it needs no API key and no
download, and it is fast even on an old Intel MacBook. The voice is picked
per reply from the text's script/language, because one macOS voice can only
speak its own language well:

* Cyrillic text           -> Russian voice (``Milena``)
* Uzbek Latin text        -> Turkish voice (``Yelda``); macOS has no Uzbek
                             voice and Turkish phonetics read Uzbek Latin best
* everything else         -> English voice (``Samantha``)

Voices can be overridden with ``JARVIS_SAY_VOICE_{RU,UZ,EN}``, or by passing
an explicit ``voice_id`` (then it is used for every reply).
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import List

from openjarvis.core.registry import TTSRegistry
from openjarvis.speech.tts import TTSBackend, TTSResult

DEFAULT_VOICES = {"ru": "Milena", "uz": "Yelda", "en": "Samantha"}

_CYRILLIC = re.compile(r"[Ѐ-ӿ]")
# Letters/digraphs and short words that are very common in Uzbek Latin text
# and rare in English.
_UZ_MARKERS = re.compile(
    r"(o['ʻ‘’`]|g['ʻ‘’`]|\b(va|bu|men|siz|sizga|uchun|bilan|qanday|"
    r"yordam|salom|rahmat|kerak|emas|bor|yo'q|ham|bo'l\w*|qil\w*)\b|"
    r"\w+(lar|ning|dagi|ga|da|dan|ni)\b)",
    re.IGNORECASE,
)

_SAMPLE_RATE = 24000


def detect_language(text: str) -> str:
    """Best-effort ``ru`` / ``uz`` / ``en`` guess for picking a voice."""
    if not text.strip():
        return "en"
    letters = [c for c in text if c.isalpha()]
    if letters:
        cyr = sum(1 for c in letters if _CYRILLIC.match(c))
        if cyr / len(letters) > 0.3:
            return "ru"
    words = max(1, len(text.split()))
    if len(_UZ_MARKERS.findall(text)) / words >= 0.2:
        return "uz"
    return "en"


def voice_for_language(lang: str) -> str:
    env = os.environ.get(f"JARVIS_SAY_VOICE_{lang.upper()}", "").strip()
    return env or DEFAULT_VOICES.get(lang, DEFAULT_VOICES["en"])


@TTSRegistry.register("macos_say")
class MacOSSayTTSBackend(TTSBackend):
    """Synthesize with the macOS ``say`` command into 16-bit WAV."""

    backend_id = "macos_say"

    def __init__(self, *, executable: str = "") -> None:
        self._say = executable or shutil.which("say") or ""

    def synthesize(
        self,
        text: str,
        *,
        voice_id: str = "",
        speed: float = 1.0,
        output_format: str = "wav",
    ) -> TTSResult:
        if not self._say:
            raise RuntimeError("macOS 'say' command not found")
        lang = detect_language(text)
        voice = voice_id or voice_for_language(lang)
        # ``say`` speaks ~175-200 words per minute by default.
        rate = str(max(80, int(185 * (speed or 1.0))))
        with tempfile.TemporaryDirectory(prefix="jarvis-say-") as tmp:
            out = Path(tmp) / "speech.wav"
            cmd = [
                self._say,
                "-v",
                voice,
                "-r",
                rate,
                "-o",
                str(out),
                "--file-format=WAVE",
                f"--data-format=LEI16@{_SAMPLE_RATE}",
                "--",
                text,
            ]
            subprocess.run(cmd, check=True, capture_output=True, timeout=120)
            audio = out.read_bytes()
        return TTSResult(
            audio=audio,
            format="wav",
            voice_id=voice,
            sample_rate=_SAMPLE_RATE,
            metadata={"backend": "macos_say", "language": lang},
        )

    def available_voices(self) -> List[str]:
        if not self._say:
            return []
        try:
            out = subprocess.run(
                [self._say, "-v", "?"],
                check=True,
                capture_output=True,
                text=True,
                timeout=10,
            ).stdout
        except Exception:
            return []
        return [line.split("  ")[0].strip() for line in out.splitlines() if line]

    def health(self) -> bool:
        return sys.platform == "darwin" and bool(self._say)


__all__ = [
    "DEFAULT_VOICES",
    "MacOSSayTTSBackend",
    "detect_language",
    "voice_for_language",
]
