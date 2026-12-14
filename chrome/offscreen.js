// Captures tab audio, keeps it audible, and streams 16 kHz PCM to the local Whisper server.

const SERVER = "ws://127.0.0.1:8765";
let ctx, media, ws, node, config = { target: "en", source: "auto" };
let active = false, retry;

function send(msg) { chrome.runtime.sendMessage(msg).catch(() => {}); }

function connect() {
  if (!active) return;
  ws = new WebSocket(SERVER);
  ws.binaryType = "arraybuffer";
  ws.onopen = () => ws.send(JSON.stringify({ type: "config", ...config }));
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (m.type === "caption") send({ cmd: "caption", text: m.text, final: m.final });
    else if (m.type === "status" && m.message === "connected") send({ cmd: "status", text: "Listening…" });
    else if (m.type === "status") send({ cmd: "status", text: m.message });
  };
  ws.onclose = () => {
    if (!active) return;
    send({ cmd: "status", text: "Caption server not running. Start it with: server/run.sh" });
    clearTimeout(retry);
    retry = setTimeout(connect, 2000);
  };
}

async function start(streamId) {
  media = await navigator.mediaDevices.getUserMedia({
    audio: { mandatory: { chromeMediaSource: "tab", chromeMediaSourceId: streamId } },
  });
  ctx = new AudioContext();
  const src = ctx.createMediaStreamSource(media);
  src.connect(ctx.destination); // capturing mutes the tab; play it back
  await ctx.audioWorklet.addModule("pcm-worklet.js");
  node = new AudioWorkletNode(ctx, "pcm-16k");
  node.port.onmessage = (e) => { if (ws?.readyState === WebSocket.OPEN) ws.send(e.data); };
  src.connect(node);
  media.getAudioTracks()[0].onended = () => send({ cmd: "ended" });
  active = true;
  connect();
}

function stop() {
  active = false;
  clearTimeout(retry);
  ws?.close();
  media?.getTracks().forEach((t) => t.stop());
  ctx?.close();
  ws = media = ctx = node = null;
}

chrome.runtime.onMessage.addListener((msg) => {
  if (msg.to !== "offscreen") return;
  if (msg.cmd === "start") {
    config = { target: msg.target, source: msg.source };
    start(msg.streamId).catch((e) => send({ cmd: "status", text: "Audio capture failed: " + e.message }));
  } else if (msg.cmd === "config") {
    config = { target: msg.target, source: msg.source };
    if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ type: "config", ...config }));
  } else if (msg.cmd === "stop") {
    stop();
  }
});
