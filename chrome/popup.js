const $ = (id) => document.getElementById(id);

function fill(select, first, current) {
  for (const [code, name] of [first, ...CAPTION_LANGUAGES]) {
    select.add(new Option(name, code, false, code === current));
  }
}

async function init() {
  const s = await chrome.storage.local.get({ target: "en", source: "auto", size: "28" });
  fill($("target"), ["original", "Original (no translation)"], s.target);
  fill($("source"), ["auto", "Auto-detect"], s.source);
  $("size").value = s.size;

  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  const { capturingTabId } = await chrome.runtime.sendMessage({ cmd: "state" });
  const running = capturingTabId === tab.id;
  $("toggle").textContent = running ? "Stop captions" : "Start captions on this tab";
  $("toggle").classList.toggle("stop", running);
  if (capturingTabId && !running) $("status").textContent = "Captions are running on another tab.";

  for (const id of ["target", "source", "size"]) {
    $(id).onchange = () => {
      chrome.storage.local.set({ [id]: $(id).value });
      chrome.runtime.sendMessage({ cmd: "settings" });
    };
  }

  $("toggle").onclick = async () => {
    if (running) {
      await chrome.runtime.sendMessage({ cmd: "stop" });
      window.close();
      return;
    }
    try {
      // Must be called from a user gesture (this click).
      const streamId = await chrome.tabCapture.getMediaStreamId({ targetTabId: tab.id });
      const res = await chrome.runtime.sendMessage({ cmd: "start", streamId, tabId: tab.id });
      if (res?.error) throw new Error(res.error);
      window.close();
    } catch (e) {
      $("status").textContent = "Could not start: " + e.message;
    }
  };
}

init();
