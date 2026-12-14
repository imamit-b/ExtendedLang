"""Convert a Hugging Face Whisper checkpoint to CTranslate2 (int8) for faster-whisper.

Usage:  .venv/bin/python convert_model.py <hf-model-id> [output-dir]
Needs:  pip install -r requirements-translate.txt   (transformers + torch)
"""

import json
import shutil
import sys
from pathlib import Path

MODELS_DIR = Path(__file__).resolve().parent / "models"


def local_path(model_id: str) -> Path:
    return MODELS_DIR / model_id.replace("/", "__")


def convert(model_id: str, out: Path | None = None) -> Path:
    out = out or local_path(model_id)
    if (out / "model.bin").exists():
        return out
    import ctranslate2
    from transformers import WhisperProcessor

    tmp = out.with_suffix(".tmp")
    shutil.rmtree(tmp, ignore_errors=True)
    print(f"Converting {model_id} -> {out} (one-time download + conversion)...", flush=True)
    ctranslate2.converters.TransformersConverter(model_id).convert(str(tmp), quantization="int8")

    # faster-whisper needs tokenizer.json and the feature-extractor settings.
    processor = WhisperProcessor.from_pretrained(model_id)
    processor.tokenizer.save_pretrained(tmp)
    processor.feature_extractor.save_pretrained(tmp)
    if not (tmp / "tokenizer.json").exists():
        from transformers import WhisperTokenizerFast
        WhisperTokenizerFast.from_pretrained(model_id).save_pretrained(tmp)
    (tmp / "source.json").write_text(json.dumps({"hf_model": model_id}))
    shutil.rmtree(out, ignore_errors=True)
    tmp.rename(out)
    return out


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    print(convert(sys.argv[1], Path(sys.argv[2]) if len(sys.argv) > 2 else None))
