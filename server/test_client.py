"""Stream a WAV file to the running server and print the captions it returns.

Usage:
  .venv/bin/python test_client.py clip.wav [target] [source]
  .venv/bin/python test_client.py tamil_clip.wav en          # Tamil speech -> English
  .venv/bin/python test_client.py movie.wav hi ta            # force spoken=Tamil, show Hindi

Any 16-bit PCM WAV works (it is downmixed and resampled to 16 kHz mono).
"""

import asyncio
import json
import sys
import wave

import numpy as np
from websockets.asyncio.client import connect


def load_16k(path: str) -> bytes:
    with wave.open(path) as w:
        if w.getsampwidth() != 2:
            sys.exit("Need a 16-bit PCM WAV. Convert with: ffmpeg -i in.mp4 -ac 1 -ar 16000 out.wav")
        rate, ch = w.getframerate(), w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float32)
    x = x.reshape(-1, ch).mean(axis=1)
    if rate != 16000:
        n = int(len(x) * 16000 / rate)
        x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    return x.astype("<i2").tobytes()


async def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    path = sys.argv[1]
    target = sys.argv[2] if len(sys.argv) > 2 else "en"
    source = sys.argv[3] if len(sys.argv) > 3 else "auto"
    pcm = load_16k(path) + b"\x00" * 16000 * 2 * 2  # 2 s of silence to flush the last line

    async with connect("ws://127.0.0.1:8765") as ws:
        await ws.send(json.dumps({"type": "config", "target": target, "source": source}))

        async def reader():
            async for msg in ws:
                m = json.loads(msg)
                if m["type"] == "caption" and m["final"]:
                    print(f"[{m['lang']}] {m['text']}", flush=True)
                elif m["type"] == "status" and m["message"] != "connected":
                    print("status:", m["message"], flush=True)

        task = asyncio.create_task(reader())
        for i in range(0, len(pcm), 3200):  # real-time pace, 100 ms chunks
            await ws.send(pcm[i : i + 3200])
            await asyncio.sleep(0.1)
        await asyncio.sleep(10)
        task.cancel()


if __name__ == "__main__":
    asyncio.run(main())
