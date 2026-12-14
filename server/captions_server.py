"""Live caption server: streaming audio in, captions out, all local.

Protocol (WebSocket, ws://127.0.0.1:8765):
  client -> server  binary : 16 kHz mono signed 16-bit little-endian PCM
  client -> server  text   : {"type": "config", "target": "hi", "source": "auto"}
                             target "" or "original" = no translation
  server -> client  text   : {"type": "caption", "text": str, "final": bool, "lang": str}
                             {"type": "status", "message": str}
"""

import argparse
import asyncio
import json
import logging
import re
import time
from pathlib import Path

import numpy as np
from faster_whisper import WhisperModel
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

import convert_model
from languages import LANGUAGES
from translator import Translator

SR = 16000
FRAME = 480  # 30 ms analysis frame for the energy detector

# Phrases Whisper tends to invent on music or silence.
HALLUCINATIONS = {
    "thank you.", "thanks for watching!", "thanks for watching.", "thank you for watching.",
    "please subscribe.", "subtitles by the amara.org community", "you", ".", "bye.",
}

log = logging.getLogger("captions")
SPECIALISTS_FILE = Path(__file__).resolve().parent / "models.json"


def load_specialists() -> dict[str, str]:
    if not SPECIALISTS_FILE.exists():
        return {}
    data = json.loads(SPECIALISTS_FILE.read_text())
    return {k: v for k, v in data.items() if not k.startswith("_") and v}


def pick_device(requested: str) -> str:
    """auto: CUDA if present, Apple-silicon GPU (MPS) on Macs, else CPU."""
    if requested != "auto":
        return requested
    import platform
    import ctranslate2
    if ctranslate2.get_cuda_device_count() > 0:
        return "cuda"
    if platform.system() == "Darwin" and platform.machine() == "arm64":
        try:
            ctranslate2.get_supported_compute_types("mps")
            return "mps"
        except Exception:
            pass
    return "cpu"


def collapse_repeats(text: str) -> str:
    """Cut Whisper's runaway loops ("the same, the same, the same...") to one copy."""
    return re.sub(r"(.{2,60}?)(?:[\s,.]*\1){2,}", r"\1", text)


class Engine:
    """Whisper models shared by every client, used by one job at a time.

    The general model detects the spoken language. If models.json names a
    specialist for that language, the specialist transcribes it and NLLB
    translates. Otherwise the general model transcribes (or translates to English).
    """

    def __init__(self, model: str, device: str, compute_type: str, use_specialists: bool = True):
        log.info("Loading Whisper '%s' (first run downloads it)...", model)
        device = pick_device(device)
        try:
            self.model = WhisperModel(model, device=device, compute_type=compute_type)
        except Exception as e:
            if device == "cpu":
                raise
            log.warning("Device %s failed (%s); falling back to CPU", device, e)
            device = "cpu"
            self.model = WhisperModel(model, device=device, compute_type=compute_type)
        self.device, self.compute_type = device, compute_type
        log.info("Running on %s (%s)", device, compute_type)
        self.lock = asyncio.Lock()
        self.translator = Translator()
        self.specialist_ids = load_specialists() if use_specialists else {}
        self.specialists: dict[str, WhisperModel | None] = {}
        if self.specialist_ids:
            log.info("Specialist models: %s", ", ".join(f"{k}={v}" for k, v in self.specialist_ids.items()))
        log.info("Whisper ready")

    def _specialist(self, lang: str) -> WhisperModel | None:
        if lang not in self.specialist_ids:
            return None
        if lang not in self.specialists:
            model_id = self.specialist_ids[lang]
            try:
                path = convert_model.convert(model_id)
                self.specialists[lang] = WhisperModel(str(path), device=self.device, compute_type=self.compute_type)
                log.info("Loaded specialist for %s: %s", lang, model_id)
            except Exception as e:  # missing transformers, bad model id, no network...
                log.warning("Specialist %s unavailable (%s); using the general model", model_id, e)
                self.specialists[lang] = None
        return self.specialists[lang]

    def _detect(self, audio: np.ndarray, source: str | None, hint: str | None) -> str:
        if source:
            return source
        lang, prob, _ = self.model.detect_language(audio=audio)
        # Short or unclear clips: stay with the language of the previous line.
        if hint and lang != hint and (audio.size < 2 * SR or prob < 0.7):
            return hint
        return lang

    @staticmethod
    def _run(model: WhisperModel, audio: np.ndarray, lang: str, task: str) -> str:
        segments, _info = model.transcribe(
            audio,
            language=lang,
            task=task,
            beam_size=1,
            best_of=1,
            temperature=[0.0, 0.2, 0.4],  # retry hotter when the output loops
            condition_on_previous_text=False,
            vad_filter=False,
            without_timestamps=True,
        )
        parts = []
        for s in segments:
            if s.no_speech_prob > 0.6 and s.avg_logprob < -0.8:
                continue
            t = s.text.strip()
            if t and t.lower() not in HALLUCINATIONS:
                parts.append(t)
        return collapse_repeats(" ".join(parts))

    def _caption_sync(self, audio: np.ndarray, source: str | None, target: str, hint: str | None):
        lang = self._detect(audio, source, hint)
        specialist = self._specialist(lang)
        if specialist is None and target == "en" and lang != "en":
            return self._run(self.model, audio, lang, "translate"), lang  # Whisper's own translation
        text = self._run(specialist or self.model, audio, lang, "transcribe")
        if text and target and target != lang:
            translated = self.translator.translate(text, lang, target)
            if translated is not None:
                text = translated
        return text, lang

    async def caption(self, audio: np.ndarray, source: str | None, target: str, hint: str | None = None):
        """Return (text in target language, spoken language)."""
        async with self.lock:
            return await asyncio.to_thread(self._caption_sync, audio, source, target, hint)


class Session:
    """Turns one client's audio stream into partial and final captions."""

    def __init__(self, ws, engine: Engine, args):
        self.ws = ws
        self.engine = engine
        self.args = args
        self.target = "en"
        self.source: str | None = None
        self.buf = np.zeros(0, dtype=np.float32)
        self.had_speech = False
        self.silence = 0.0  # seconds of trailing silence
        self.last_partial = 0.0
        self.last_partial_len = 0
        self.busy = False
        self.lang_hint: str | None = None
        self.warned_translation = False

    def add_audio(self, data: bytes):
        pcm = np.frombuffer(data, dtype="<i2").astype(np.float32) / 32768.0
        if pcm.size == 0:
            return
        self.buf = np.concatenate([self.buf, pcm])
        for i in range(0, pcm.size, FRAME):
            frame = pcm[i : i + FRAME]
            rms = float(np.sqrt(np.mean(frame * frame)))
            if rms >= self.args.threshold:
                self.had_speech = True
                self.silence = 0.0
            else:
                self.silence += frame.size / SR
        if not self.had_speech and self.buf.size > SR:
            self.buf = self.buf[-int(0.3 * SR):]  # keep a little lead-in

    def configure(self, msg: dict):
        target = (msg.get("target") or "").strip().lower()
        self.target = "" if target in ("", "original", "none") else target
        source = (msg.get("source") or "auto").strip().lower()
        self.source = None if source in ("", "auto") else source
        log.info("Client config: source=%s target=%s", self.source or "auto", self.target or "original")

    async def send(self, payload: dict):
        try:
            await self.ws.send(json.dumps(payload, ensure_ascii=False))
        except ConnectionClosed:
            pass  # client left while we were transcribing

    async def run_job(self, final: bool):
        audio = self.buf.copy()
        if final:
            self.buf = np.zeros(0, dtype=np.float32)
            self.had_speech = False
            self.silence = 0.0
            self.last_partial_len = 0
        else:
            self.last_partial_len = audio.size
        self.last_partial = time.monotonic()
        self.busy = True
        try:
            text, lang = await self.engine.caption(audio, self.source, self.target, self.lang_hint)
            if final and text:
                self.lang_hint = lang
            tr = self.engine.translator
            if not tr.available and not self.warned_translation and self.target not in ("", "en"):
                self.warned_translation = True
                await self.send({"type": "status", "message": tr.error})
            if text or final:
                await self.send({"type": "caption", "text": text, "final": final, "lang": lang})
        finally:
            self.busy = False

    async def scheduler(self):
        while True:
            await asyncio.sleep(0.25)
            if self.busy or not self.had_speech:
                continue
            dur = self.buf.size / SR
            if dur < 0.6:
                continue
            if self.silence >= self.args.pause or dur >= self.args.max_chunk:
                asyncio.create_task(self.run_job(final=True))
            elif (time.monotonic() - self.last_partial >= self.args.partial_every
                  and self.buf.size - self.last_partial_len > 0.3 * SR):
                asyncio.create_task(self.run_job(final=False))


async def handler(ws, engine: Engine, args):
    log.info("Client connected: %s", ws.remote_address)
    session = Session(ws, engine, args)
    await session.send({"type": "status", "message": "connected"})
    task = asyncio.create_task(session.scheduler())
    try:
        async for msg in ws:
            if isinstance(msg, bytes):
                session.add_audio(msg)
            else:
                try:
                    data = json.loads(msg)
                except json.JSONDecodeError:
                    continue
                if data.get("type") == "config":
                    session.configure(data)
    finally:
        task.cancel()
        log.info("Client disconnected")


async def main():
    p = argparse.ArgumentParser(description="Local live-caption server (Whisper)")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=8765)
    p.add_argument("--model", default="small",
                   help="tiny | base | small | medium | large-v3 (larger = better, slower)")
    p.add_argument("--device", default="auto", help="auto | cpu | mps | cuda")
    p.add_argument("--compute-type", default="int8",
                   help="int8 (default) | float16 | int8_float16 ...")
    p.add_argument("--threshold", type=float, default=0.008, help="speech RMS threshold")
    p.add_argument("--pause", type=float, default=0.6, help="seconds of silence that end a line")
    p.add_argument("--max-chunk", type=float, default=8.0, help="force a line after this many seconds")
    p.add_argument("--partial-every", type=float, default=1.0, help="seconds between live updates")
    p.add_argument("--preload-translator", action="store_true")
    p.add_argument("--no-specialists", action="store_true", help="ignore models.json")
    args = p.parse_args()

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s: %(message)s")
    engine = Engine(args.model, args.device, args.compute_type, not args.no_specialists)
    if args.preload_translator:
        await asyncio.to_thread(engine.translator._load)

    async with serve(lambda ws: handler(ws, engine, args), args.host, args.port, max_size=2**22):
        log.info("Listening on ws://%s:%d  (languages: %s)", args.host, args.port, ", ".join(LANGUAGES))
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())
