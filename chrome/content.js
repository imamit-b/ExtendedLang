// Caption overlay injected into the captured tab. Draggable; follows full-screen players.
(() => {
  if (window.__liveCaptions) return;
  window.__liveCaptions = true;

  const host = document.createElement("div");
  host.style.cssText = "all:initial;position:fixed;left:50%;bottom:8%;transform:translateX(-50%);" +
    "z-index:2147483647;max-width:80vw;cursor:move;pointer-events:auto;";
  const root = host.attachShadow({ mode: "closed" });
  root.innerHTML = `
    <style>
      .box { background: rgba(0,0,0,.75); color: #fff; border-radius: 10px; padding: 8px 16px;
             font: 600 28px/1.3 system-ui, sans-serif; text-align: center; text-shadow: 0 1px 3px #000;
             opacity: 0; transition: opacity .25s; user-select: none; }
      .box.on { opacity: 1; }
      .old { opacity: .6; }
      .live { color: #ffeb99; }
    </style>
    <div class="box"></div>`;
  const box = root.querySelector(".box");
  document.documentElement.appendChild(host);

  let finals = [], partial = "", hide;

  function render() {
    const lines = finals.slice(partial ? -1 : -2);
    box.replaceChildren();
    lines.forEach((t, i) => {
      const d = document.createElement("div");
      d.textContent = t;
      if (i < lines.length - 1 || partial) d.className = "old";
      box.appendChild(d);
    });
    if (partial) {
      const d = document.createElement("div");
      d.className = "live";
      d.textContent = partial;
      box.appendChild(d);
    }
    box.classList.toggle("on", box.childElementCount > 0);
    clearTimeout(hide);
    hide = setTimeout(() => { finals = []; partial = ""; box.classList.remove("on"); }, 7000);
  }

  // Keep the overlay visible in full-screen mode (e.g. YouTube player).
  document.addEventListener("fullscreenchange", () => {
    const fs = document.fullscreenElement;
    (fs && fs.tagName !== "VIDEO" ? fs : document.documentElement).appendChild(host);
  });

  // Drag to reposition.
  host.addEventListener("pointerdown", (e) => {
    const r = host.getBoundingClientRect();
    const dx = e.clientX - r.left, dy = e.clientY - r.top;
    host.setPointerCapture(e.pointerId);
    const move = (ev) => {
      host.style.transform = "none";
      host.style.bottom = "auto";
      host.style.left = ev.clientX - dx + "px";
      host.style.top = ev.clientY - dy + "px";
    };
    host.addEventListener("pointermove", move);
    host.addEventListener("pointerup", () => host.removeEventListener("pointermove", move), { once: true });
  });

  chrome.runtime.onMessage.addListener((msg) => {
    if (msg.cmd === "caption") {
      if (msg.final) {
        if (msg.text) finals = [...finals, msg.text].slice(-2);
        partial = "";
      } else {
        partial = msg.text;
      }
      render();
    } else if (msg.cmd === "status") {
      finals = [msg.text];
      partial = "";
      render();
    } else if (msg.cmd === "style") {
      box.style.fontSize = msg.size + "px";
    } else if (msg.cmd === "remove") {
      host.remove();
      window.__liveCaptions = false;
    }
  });
})();
