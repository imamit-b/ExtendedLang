"""Offline text translation with Meta's NLLB-200 (loaded lazily).

Only needed when the target language is not English and not the spoken
language. Install with: pip install -r requirements-translate.txt
"""

import logging
import threading
from functools import lru_cache

from languages import LANGUAGES

log = logging.getLogger("translator")


class Translator:
    def __init__(self, model_name: str = "facebook/nllb-200-distilled-600M"):
        self.model_name = model_name
        self._model = None
        self._tok = None
        self._device = "cpu"
        self._lock = threading.Lock()
        self.available = True
        self.error = ""

    def _load(self) -> bool:
        if self._model is not None:
            return True
        if not self.available:
            return False
        try:
            import torch
            from transformers import AutoModelForSeq2SeqLM, AutoTokenizer
        except ImportError:
            self.available = False
            self.error = "Translation not installed: pip install -r requirements-translate.txt"
            log.warning(self.error)
            return False
        log.info("Loading translation model %s (first run downloads ~2.5 GB)...", self.model_name)
        self._device = "mps" if torch.backends.mps.is_available() else "cpu"
        self._tok = AutoTokenizer.from_pretrained(self.model_name)
        self._model = AutoModelForSeq2SeqLM.from_pretrained(self.model_name).to(self._device).eval()
        log.info("Translation model ready on %s", self._device)
        return True

    def translate(self, text: str, src: str, tgt: str) -> str | None:
        """Translate text between ISO-639-1 codes. Returns None if unavailable."""
        if not text.strip() or src == tgt:
            return text
        if src not in LANGUAGES or tgt not in LANGUAGES:
            return None
        with self._lock:
            if not self._load():
                return None
            return self._translate_cached(text, src, tgt)

    @lru_cache(maxsize=512)
    def _translate_cached(self, text: str, src: str, tgt: str) -> str:
        import torch

        self._tok.src_lang = LANGUAGES[src][1]
        inputs = self._tok(text, return_tensors="pt").to(self._device)
        with torch.inference_mode():
            out = self._model.generate(
                **inputs,
                forced_bos_token_id=self._tok.convert_tokens_to_ids(LANGUAGES[tgt][1]),
                max_length=256,
                num_beams=1,
            )
        return self._tok.batch_decode(out, skip_special_tokens=True)[0]
