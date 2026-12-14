# ExtendedLang

**Live subtitles for any movie, documentary or video, in the language you choose, even when the film has no subtitles.**

ExtendedLang listens to the sound your computer is playing, turns the speech into text with
[Whisper](https://github.com/openai/whisper), translates it, and shows it as a floating subtitle bar.
It works with any player: VLC, IINA, QuickTime, Netflix or YouTube in a browser, a video call, a game.

Everything runs **on your own computer**. No account, no API key, no audio leaves your machine.

```
 Tamil film playing in VLC ──► ExtendedLang hears the audio ──► "Good morning to everyone.
                                                                 Today we're going to talk
                                                                 about AI and the future of work."
```

---

## Contents

1. [What you get](#what-you-get)
2. [Device support](#device-support)
3. [Requirements](#requirements)
4. [Step-by-step setup](#step-by-step-setup)
5. [Watching a film with subtitles](#watching-a-film-with-subtitles)
6. [Languages](#languages)
7. [Adding more languages](#adding-more-languages)
8. [Server options](#server-options)
9. [Troubleshooting](#troubleshooting)
10. [How it works](#how-it-works)
11. [Privacy and licences](#privacy-and-licences)
12. [Contributing](#contributing)

---

## What you get

| Part | Folder | What it does |
|---|---|---|
| **Caption server** | `server/` | Turns speech into subtitles with Whisper and translates them. Both apps below need it running. |
| **macOS app** | `mac/` | A menu-bar app (**CC**) that hears *all* system audio, from any app. Subtitles float above every window, on every screen, including full-screen video. |
| **Browser extension** | `chrome/` | Subtitles for one browser tab (Chrome, Edge, Brave, Arc). Works on Windows, Linux and macOS. |

Features:

- **Any spoken language in, your language out.** Pick the caption language from the menu.
- **Auto-detects the spoken language**, or you can fix it for better accuracy.
- **Language-specialist models** for Tamil, Telugu, Kannada and Malayalam (more can be added).
- Live text appears while people are still talking, then settles into the final line.
- Adjustable text size, drag to move, click-through mode, and works over full-screen players.

---

## Device support

| | macOS (Apple Silicon M1–M5) | macOS (Intel) | Windows | Linux |
|---|---|---|---|---|
| Caption server | ✅ GPU-accelerated (Metal) | ✅ CPU (slower) | ✅ CPU, or NVIDIA GPU | ✅ CPU, or NVIDIA GPU |
| System-wide subtitles (any app) | ✅ macOS app | ✅ macOS app | ❌ not yet ([help wanted](#contributing)) | ❌ not yet |
| Browser-tab subtitles | ✅ extension | ✅ extension | ✅ extension | ✅ extension |

- **macOS app:** macOS 14 Sonoma or newer.
- **Extension:** Chrome 116 or newer, or a recent Edge, Brave or Arc.

> **Tested so far:** the caption server on macOS 27 / Apple M5, end-to-end with recorded speech
> in English, Spanish, Tamil, Telugu, Kannada and Malayalam. The macOS app and the extension build and
> load, but they are new, so please report issues. Windows and Linux server steps are standard Python
> and have not been tested yet.

**Speed** (Apple M5, `small` model, time to caption one 6–7 s spoken line):

| Spoken language | Caption language | Time |
|---|---|---|
| English | English | 0.6 s |
| Spanish | English | 0.5 s |
| Tamil / Kannada | English | 2.2 – 2.5 s |
| Telugu / Malayalam | English | 3.0 – 3.6 s |

Older or Intel Macs and CPU-only PCs will be slower. Use `--model base` if captions fall behind.

---

## Requirements

| What | Version | Notes |
|---|---|---|
| Python | 3.10 – 3.13 | `python3 --version` |
| Disk space | ~6 GB | Whisper ~0.5 GB, translation model ~2.5 GB, each language specialist ~1.5 GB (downloaded only when that language is heard) |
| Memory | 8 GB min, 16 GB recommended | |
| Xcode Command Line Tools | macOS app only | `xcode-select --install` |
| Chrome / Edge / Brave | extension only | |
| Internet | first run only | to download models; after that everything works offline |

---

## Step-by-step setup

### Step 1: Download ExtendedLang

```bash
git clone https://github.com/imamit-b/ExtendedLang.git
cd ExtendedLang
```

### Step 2: Start the caption server

**macOS / Linux:**

```bash
cd server
./run.sh
```

**Windows (PowerShell):**

```powershell
cd server
py -m venv .venv
.venv\Scripts\pip install -r requirements.txt -r requirements-translate.txt
.venv\Scripts\python captions_server.py
```

The first start installs Python packages and downloads the Whisper model, which takes a few minutes.
It is ready when you see:

```
captions: Listening on ws://127.0.0.1:8765
```

Leave this window open while you watch. (The macOS app can start the server for you after the first run.)

### Step 3a: macOS, subtitles for every app

```bash
cd mac
./build.sh
open build/ExtendedLang.app
```

1. A **CC** item appears in the menu bar at the top of the screen.
2. macOS asks for permission to record the screen and system audio. Open
   **System Settings › Privacy & Security › Screen & System Audio Recording**, turn on **ExtendedLang**,
   then quit and reopen the app. ExtendedLang only uses the audio.
3. Click **CC › Caption Language** and pick the language you want to read.
4. Play any video. Subtitles appear near the bottom of the screen.

Optional: drag `mac/build/ExtendedLang.app` into **Applications**.

### Step 3b: Browser extension, subtitles for a browser tab

1. Open `chrome://extensions` (Edge: `edge://extensions`).
2. Turn on **Developer mode** (top-right).
3. Click **Load unpacked** and select the `chrome` folder inside ExtendedLang.
4. Pin the extension: click the puzzle icon, then the pin next to **ExtendedLang**.
5. Open the tab with your video. Click the ExtendedLang icon or press **Alt+Shift+C**.
6. Pick the **Caption language**, then click **Start captions on this tab**.

The tab keeps playing sound normally. Click **Stop captions** in the same popup to stop.

> Use the macOS app **or** the extension for a video, not both at once, or each line will show twice.

---

## Watching a film with subtitles

1. Start the server (Step 2).
2. Start the macOS app (any player) or the extension (browser player).
3. **Caption Language:** the language you want to *read*.
4. **Spoken Language:** leave on *Auto-detect*. If the film is in one language, set it, for example
   *Tamil*. This is more accurate and a little faster.
5. Play the film. Each line appears 1–4 s after it is spoken.
   - Pause the film for a moment if you want to catch up on a long line.
   - **Text Size** changes the font. Drag the subtitle bar to move it.
   - **Click-Through** lets mouse clicks pass through the bar to the player beneath.
6. Tips for better results:
   - Music and loud effects make recognition harder. Dialogue-heavy films and documentaries work best.
   - For more accuracy in languages without a specialist, restart the server with `./run.sh --model medium`.

---

## Languages

**Caption languages** (what you read): English, Hindi, Bengali, Tamil, Telugu, Marathi, Gujarati,
Kannada, Malayalam, Punjabi, Urdu, Spanish, French, German, Italian, Portuguese, Dutch, Swedish, Polish,
Ukrainian, Russian, Turkish, Arabic, Persian, Hebrew, Chinese, Japanese, Korean, Vietnamese, Thai,
Indonesian, and *Original* (no translation).

**Spoken languages** (what the film is in): all ~99 languages Whisper knows. Translation from a spoken
language needs it in the list above, or English as the caption language.

How each caption is produced:

| Spoken language | Caption language | Route |
|---|---|---|
| Has a specialist (ta, te, kn, ml) | any | Specialist Whisper writes it down → NLLB-200 translates |
| Any other | English | Whisper translates straight to English |
| Any other | Original | Whisper writes it down as spoken |
| Any other | Other language | Whisper writes it down → NLLB-200 translates |

Tested (synthetic speech, auto-detect):

| Spoken | Caption | Result |
|---|---|---|
| Tamil | English | "Good morning to everyone. Today we're going to talk about AI and the future of work." |
| Telugu | English | "Good morning to all. Today we are going to talk about artificial intelligence and the future of work." |
| Malayalam | English | "Good morning to everyone. Today we're going to talk about AI and the future of work." |
| Kannada | English | "Good morning to all today we are going to talk about artificial intelligence and the future of work." |
| Spanish | English | "Good morning to all. Today we are going to talk about artificial intelligence and the future of work." |
| English | Hindi | "नमस्कार सभी, लाइव कैप्शन टेस्ट में आपका स्वागत है…" |

Without the specialists, the general Whisper model got these four Indian languages badly wrong. That is
why specialist models matter for languages Whisper was not trained on much.

---

## Adding more languages

There are two kinds of addition. Do whichever you need.

### A. Add a new *caption* language (a language you want to read)

1. Find the language's NLLB-200 code in the
   [FLORES-200 list](https://github.com/facebookresearch/flores/blob/main/flores200/README.md#languages-in-flores-200),
   for example `asm_Beng` for Assamese.
2. Add it to **`server/languages.py`** with its 2-letter ISO-639-1 code (the code Whisper uses):
   ```python
   "as": ("Assamese", "asm_Beng"),
   ```
3. Add the same code and name to the two menus:
   - `mac/Sources/ExtendedLang/Languages.swift`: `("as", "Assamese"),`
   - `chrome/languages.js`: `["as", "Assamese"],`
4. Restart the server. Rebuild the macOS app (`./build.sh`) and reload the extension on `chrome://extensions`.

### B. Make a *spoken* language more accurate (a specialist model)

If Whisper does poorly on a language, a model fine-tuned on that language is usually much better.

1. Search [Hugging Face](https://huggingface.co/models?search=whisper) for `whisper <language>`,
   for example `whisper marathi`. Prefer models with many downloads and a word-error-rate (WER) on their page.
2. Add it to **`server/models.json`**, keyed by the ISO-639-1 code:
   ```json
   "mr": "some-user/whisper-marathi-medium"
   ```
3. Make sure the language is also in `server/languages.py` (step A.2), so its text can be translated.
4. Restart the server. The model is downloaded and converted on first use.
   To do it in advance: `.venv/bin/python convert_model.py some-user/whisper-marathi-medium`.
5. Test it with a clip (any 16-bit WAV):
   ```bash
   ffmpeg -i clip.mp4 -ac 1 -ar 16000 clip.wav     # or: afconvert -f WAVE -d LEI16@16000 -c 1 clip.m4a clip.wav
   .venv/bin/python test_client.py clip.wav en     # prints [mr] <English subtitles>
   ```

Specialists already included:

| Language | Model | Licence |
|---|---|---|
| Tamil | [`vasista22/whisper-tamil-medium`](https://huggingface.co/vasista22/whisper-tamil-medium) | Apache-2.0 |
| Telugu | [`vasista22/whisper-telugu-medium`](https://huggingface.co/vasista22/whisper-telugu-medium) | Apache-2.0 |
| Kannada | [`vasista22/whisper-kannada-medium`](https://huggingface.co/vasista22/whisper-kannada-medium) | Apache-2.0 |
| Malayalam | [`kavyamanohar/AI4B-Indicwhisper-ml`](https://huggingface.co/kavyamanohar/AI4B-Indicwhisper-ml) | MIT |

Please open a pull request when you find a specialist that works well. Include a short before/after
example from `test_client.py`.

---

## Server options

```bash
./run.sh --model medium        # general Whisper model: tiny | base | small (default) | medium | large-v3
./run.sh --device cpu          # auto (default) picks Apple GPU / NVIDIA GPU / CPU
./run.sh --pause 0.8           # seconds of silence that end a subtitle line (default 0.6)
./run.sh --max-chunk 6         # longest line in seconds before it is cut (default 8)
./run.sh --threshold 0.01      # how loud speech must be (raise it for noisy soundtracks)
./run.sh --no-specialists      # ignore models.json
MINIMAL=1 ./run.sh             # skip the translation install (English / original captions only)
```

`large-v3-turbo` is fast and accurate for transcription, but it **cannot translate to English** by itself.
Use it with a caption language of *Original*, or with NLLB translation.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| "Caption server not running" | Start `server/run.sh` and wait for `Listening on ws://127.0.0.1:8765`. |
| macOS app shows nothing | Check **System Settings › Privacy & Security › Screen & System Audio Recording › ExtendedLang** is on. Quit and reopen the app. After every rebuild, macOS may ask again. |
| Subtitles lag behind | Use a smaller model (`--model base`), set the spoken language instead of auto-detect, or close heavy apps. |
| Wrong language detected | Set **Spoken Language** explicitly. |
| Random text during music | Raise `--threshold` (e.g. `0.015`). |
| "Translation not installed" | Run `./run.sh` without `MINIMAL=1`, or `.venv/bin/pip install -r requirements-translate.txt`. |
| Extension: "Could not start" | Pages like `chrome://` cannot be captured. Try a normal web page. Click the icon on the tab itself. |
| Server log for the macOS app | `~/Library/Logs/ExtendedLang-server.log` |

---

## How it works

```
┌──────── macOS app ────────────┐          ┌──────── Browser extension ────────┐
│ ScreenCaptureKit: system audio│          │ tabCapture → AudioWorklet         │
│ floating subtitle bar  ◄──┐   │          │ in-page subtitle overlay ◄──┐     │
└──────────────┬────────────┼───┘          └──────────────┬──────────────┼─────┘
               │ 16 kHz PCM │ JSON captions               │              │
               ▼            │                             ▼              │
        ┌──────────────── caption server  ws://127.0.0.1:8765 ───────────────┐
        │ speech detector → detect language → Whisper (general or specialist)│
        │                 → NLLB-200 translation → live + final captions     │
        └────────────────────────────────────────────────────────────────────┘
```

- The server cuts audio into lines at pauses (or every 8 s). While a line is still being spoken,
  it sends a live preview about once a second.
- WebSocket protocol: the client sends binary 16 kHz mono int16 PCM, plus
  `{"type":"config","target":"en","source":"auto"}`. The server replies with
  `{"type":"caption","text":"…","final":true,"lang":"ta"}`.
  Any app that speaks this protocol can use the server.

```
server/
  captions_server.py   WebSocket server, line splitting, model routing
  translator.py        NLLB-200 translation
  languages.py         caption languages + NLLB codes
  models.json          language → specialist Whisper model
  convert_model.py     Hugging Face Whisper → CTranslate2 (int8)
  test_client.py       stream a WAV file and print subtitles
mac/                   Swift menu-bar app (ScreenCaptureKit + AppKit)
chrome/                Manifest V3 extension (tabCapture + offscreen document)
```

---

## Privacy and licences

- Audio is processed only on your computer. The server listens on `127.0.0.1` (this machine only).
- Models are downloaded from Hugging Face on first use, then cached locally.
- ExtendedLang's own code: **MIT** (see `LICENSE`).
- Models keep their own licences: Whisper (MIT) and the specialists (see the table above).
  **NLLB-200 is CC-BY-NC 4.0, so translation is for non-commercial use.**
- Subtitles you generate from films are for your personal viewing. Respect the content's copyright.

---

## Contributing

Ideas that would help most:

- **Windows and Linux system-wide capture:** a small tray app using WASAPI loopback or PulseAudio/PipeWire monitor.
- **More specialist models** for languages Whisper handles poorly (see [Adding more languages](#adding-more-languages)).
- Export subtitles to an `.srt` file.
- Firefox support.

Open an issue or a pull request. Bug reports with the server log and a short audio clip are very welcome.
