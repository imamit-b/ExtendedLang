// Routes messages between the popup, the offscreen audio page and the tab overlay.

let capturingTabId = null;

async function settings() {
  return chrome.storage.local.get({ target: "en", source: "auto", size: "28" });
}

async function ensureOffscreen() {
  const contexts = await chrome.runtime.getContexts({ contextTypes: ["OFFSCREEN_DOCUMENT"] });
  if (contexts.length) return;
  await chrome.offscreen.createDocument({
    url: "offscreen.html",
    reasons: ["USER_MEDIA"],
    justification: "Capture tab audio and send it to the local caption server",
  });
}

async function injectOverlay(tabId) {
  try {
    await chrome.scripting.executeScript({ target: { tabId }, files: ["content.js"] });
    toTab({ cmd: "style", size: Number((await settings()).size) });
  } catch (e) {
    // Pages like chrome:// cannot be scripted; audio capture still runs.
    console.warn("Overlay injection failed:", e.message);
  }
}

function toTab(msg) {
  if (capturingTabId != null) chrome.tabs.sendMessage(capturingTabId, msg).catch(() => {});
}

async function start(streamId, tabId) {
  if (capturingTabId != null) await stop();
  capturingTabId = tabId;
  await chrome.storage.session.set({ capturingTabId });
  await ensureOffscreen();
  await injectOverlay(tabId);
  const s = await settings();
  await chrome.runtime.sendMessage({ to: "offscreen", cmd: "start", streamId, target: s.target, source: s.source })
    .catch(() => {});
  chrome.action.setBadgeText({ tabId, text: "CC" });
  chrome.action.setBadgeBackgroundColor({ color: "#0a66d8" });
}

async function stop() {
  chrome.runtime.sendMessage({ to: "offscreen", cmd: "stop" }).catch(() => {});
  toTab({ cmd: "remove" });
  if (capturingTabId != null) chrome.action.setBadgeText({ tabId: capturingTabId, text: "" });
  capturingTabId = null;
  await chrome.storage.session.set({ capturingTabId: null });
  const contexts = await chrome.runtime.getContexts({ contextTypes: ["OFFSCREEN_DOCUMENT"] });
  if (contexts.length) await chrome.offscreen.closeDocument();
}

chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  if (msg.to === "offscreen") return false;
  (async () => {
    if (capturingTabId == null) {
      capturingTabId = (await chrome.storage.session.get({ capturingTabId: null })).capturingTabId;
    }
    switch (msg.cmd) {
      case "state":
        reply({ capturingTabId });
        return;
      case "start":
        try { await start(msg.streamId, msg.tabId); reply({ ok: true }); }
        catch (e) { reply({ error: e.message }); }
        return;
      case "stop":
        await stop();
        reply({ ok: true });
        return;
      case "settings": {
        const s = await settings();
        chrome.runtime.sendMessage({ to: "offscreen", cmd: "config", target: s.target, source: s.source })
          .catch(() => {});
        toTab({ cmd: "style", size: Number(s.size) });
        reply({ ok: true });
        return;
      }
      case "caption":
      case "status":
        toTab(msg);
        reply({ ok: true });
        return;
      case "ended":
        await stop();
        reply({ ok: true });
        return;
    }
    reply({});
  })();
  return true;
});

// Page navigations drop the overlay; put it back.
chrome.tabs.onUpdated.addListener((tabId, info) => {
  if (tabId === capturingTabId && info.status === "complete") injectOverlay(tabId);
});
chrome.tabs.onRemoved.addListener((tabId) => {
  if (tabId === capturingTabId) stop();
});
