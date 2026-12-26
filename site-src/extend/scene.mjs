// Two Emacsen, the text that goes from one to the other, and the user as the gate between them.
// It is ordinary HTML over the player's canvas, so that the text of the Extension can be read,
// selected, and followed by a screen reader. Every state comes from simModel.
import TEXTS from "./texts.json";
import CSS from "./scene.css";
import { outcome, REPLY } from "./says.mjs";

const PARTS = ["model", "trial", "you", "yours"];
const PLACES = { model: "The model", trial: "Separate Emacs", you: "You", yours: "Your Emacs" };
const el = (tag, attrs = {}, ...kids) => {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) if (v !== undefined) node.setAttribute(k, v);
  node.append(...kids);
  return node;
};
const pad = n => String(n).padStart(2, "0");
const today = form => {
  const d = new Date(), y = d.getFullYear();
  if (form === "%d.%m.%Y") return `${pad(d.getDate())}.${pad(d.getMonth() + 1)}.${y}`;
  if (form === "%-d %B %Y") return `${d.getDate()} ${d.toLocaleString("en-US", { month: "long" })} ${y}`;
  return `${y}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
};

// What the reader can choose, and when it can be chosen.
const CHOICES = [
  { id: "code", label: "The text the model writes", names: ["works", "breaks as it loads", "breaks when used"], when: s => s.answer === 0 },
  { id: "before", label: "This Extension", names: ["is new", "has a version you approved"], when: s => s.answer === 0 && s.reached > 0 },
  { id: "also", label: "It also redefines save-buffer", names: ["no", "yes"], when: s => s.answer === 0 },
  { id: "answer", label: "Your answer", names: [null, "load", "refuse"], when: s => s.answer > 0 },
  { id: "edited", label: "Its file, later", names: ["left alone", "edited by you"], when: s => s.answer > 0 && s.file !== "none" },
  { id: "off", label: "Extensions", names: ["on", "turned off"], when: s => s.answer > 0 },
  { id: "restart", label: "Emacs", names: ["still running", "started again"], when: s => s.answer > 0 },
];

// The model takes the choices in the order they would happen. So one made after a later one
// takes the reader back to before that: what came after it has not happened.
const AFTER = { answer: { edited: 0, off: 0, restart: 0, again: 0 }, edited: { restart: 0, again: 0 }, off: { restart: 0, again: 0 }, restart: { again: 0 } };

export function mount(canvas, ctx = {}) {
  const studio = () => window.__studio, set = patch => studio().setSim(patch);
  document.head.append(el("style", {}, CSS));
  const title = el("h2", { class: "xe-title" }), says = el("p", { class: "xe-says", "aria-live": "polite" });
  const go = el("button", { type: "button", class: "xe-go" });
  const lead = el("p", { class: "xe-lead" });
  const head = el("div", { class: "xe-head" }, title, lead, says);
  // The way the text goes. On a narrow screen it also picks the panel to read.
  const way = el("div", { class: "xe-way", role: "group", "aria-label": "Where the text is, and which part to show" });
  const stops = Object.fromEntries(PARTS.map(id => {
    const b = el("button", { type: "button", "data-part": id }, el("i", { "aria-hidden": "true" }), PLACES[id]);
    b.addEventListener("click", () => { shown = id; paint(); });
    way.append(b);
    return [id, b];
  }));
  const panel = (id, name, note) => {
    const body = el("div", { class: "xe-body", tabindex: "0", role: "group", "aria-label": name });
    const box = el("section", { class: "xe-panel", "data-part": id, "aria-label": name }, el("h3", {}, name, el("small", {}, note)), body);
    return { box, body };
  };
  const model = panel("model", "The model", "in a Conversation"), trial = panel("trial", "A separate Emacs", "confined, for one try"),
    you = panel("you", "You", "the only way through"), yours = panel("yours", "The Emacs you are using", "still running");
  const panels = { model, trial, you, yours };
  const load = el("button", { type: "button", class: "xe-load" }, el("kbd", {}, "C-c C-c"), " load"), refuse = el("button", { type: "button", class: "xe-refuse" }, el("kbd", {}, "C-c C-k"), " refuse");
  const keys = el("div", { class: "xe-keys" }, load, refuse);
  you.box.append(keys);
  const echo = el("p", { class: "xe-echo", "aria-label": "Echo area" });
  yours.box.append(echo);
  const arrow = (cls, text) => el("div", { class: "xe-arrow " + cls, "aria-hidden": "true" }, el("span", {}, text));
  const arrows = { down: arrow("xe-down", "try it"), up: arrow("xe-up", "the error"), over: arrow("xe-over", "it loads"), gate: arrow("xe-gate", "") };
  const left = el("div", { class: "xe-left" }, model.box, el("div", { class: "xe-between" }, arrows.down, arrows.up), trial.box);
  const board = el("div", { class: "xe-board" }, left, arrows.over, you.box, arrows.gate, yours.box);
  const choices = el("div", { class: "xe-choices" });
  const groups = CHOICES.map(c => {
    const set1 = el("fieldset", { "data-choice": c.id }, el("legend", {}, c.label));
    const inputs = c.names.map((name, value) => {
      if (name === null) return null;
      const input = el("input", { type: "radio", name: "xe-" + c.id, value });
      input.addEventListener("change", () => { move({ ...AFTER[c.id], [c.id]: value }, c.id === "restart" && value ? 5 : 0); });
      set1.append(el("label", {}, input, el("span", {}, name)));
      return input;
    });
    choices.append(set1);
    return { ...c, set: set1, inputs };
  });
  const again = el("button", { type: "button", class: "xe-again" }, "Show me the edited file");
  again.addEventListener("click", () => { asking = true; shown = "you"; paint(); you.body.focus({ preventScroll: true }); });
  const back = el("p", { class: "xe-small xe-back" }, "If you change an earlier choice, you are back before the start of Emacs.");
  choices.append(back);
  const root = el("div", { class: "xe" }, head, way, board, el("div", { class: "xe-foot" }, go, again, choices, el("a", { class: "xe-home xe-home-low", href: "../#extend" }, "← emacs-as-harness")));
  canvas.parentElement.append(root);
  load.addEventListener("click", () => answered(1));
  refuse.addEventListener("click", () => answered(2));
  // The button that was pressed goes away, so the focus moves to the result.
  function answered(value) {
    if (asking) {
      asking = false;
      if (value === 1) set({ again: 1 });
      shown = "yours"; paint();
      (value === 1 ? groups[6].inputs[1] : again).focus({ preventScroll: true });
      return;
    }
    move({ answer: value }, 4); shown = "yours"; paint(); groups[3].inputs[value].focus({ preventScroll: true });
  }
  // Change a choice, and let the steps follow the text as far as STEP. The choices made so far are kept.
  function move(patch, step) {
    const kept = Object.fromEntries(["reached", "code", "also", "before", "answer", "edited", "off", "restart", "again"].map(id => [id, state[id]]));
    if (stepNow < step) { moving = true; studio().seekStep(step); moving = false; }
    set({ ...kept, ...patch });
  }
  go.addEventListener("click", () => {
    const s = state;
    if (s.reached < 3) move({ reached: s.reached + 1 }, s.reached + 1);
    else set({ restart: 1 });
    if (go.hidden || go.disabled) (s.reached === 2 ? you.body : groups[6].inputs[1]).focus({ preventScroll: true });
  });

  // The player's own dress, where it does not fit a page of text.
  const reset = document.getElementById("sd-reset-btn");
  if (reset) { reset.title = "Start this step over"; reset.setAttribute("aria-label", "Start this step over"); }

  // The file goes from one panel to the next. It only shows the way: the panels say the same in words.
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  function travel(from, to, back) {
    if (still.matches || innerWidth < 960 || !panels[from].box.animate) return;
    const base = board.getBoundingClientRect(), spot = id => { const r = panels[id].box.getBoundingClientRect(); return `translate(${Math.round(r.right - base.left - 126)}px, ${Math.round(r.top - base.top + 2)}px)`; };
    const file = el("div", { class: "xe-file-goes", "aria-hidden": "true" }, "insert-date.el");
    board.append(file);
    const way = [spot(from), spot(to), ...(back ? [spot(from)] : [])].map(transform => ({ transform }));
    file.animate(way, { duration: back ? 1500 : 800, easing: "ease-in-out" }).finished.catch(() => {}).then(() => file.remove());
  }

  let asking = false, moving = false;
  let state = null, key = "", stepNow = -1, shown = "model", theme = ctx.theme;
  const lines = (node, text, kind) => {
    node.replaceChildren(...text.replace(/\n$/, "").split("\n").map(line => {
      const mark = kind && /^@@/.test(line) ? "xe-hunk" : kind && line[0] === "+" ? "xe-add" : kind && line[0] === "-" ? "xe-del" : undefined;
      return el("span", { class: mark }, line + "\n");
    }));
  };
  const pre = (text, kind) => { const p = el("pre"); lines(p, text, kind); return p; };
  const row = (term, ...what) => el("div", {}, el("dt", {}, term), el("dd", {}, ...what));

  function question(s) {
    const text = [s.code, s.also, s.before].join("");
    const words = s.again || asking ? TEXTS.askedAgain[text + s.answer] : TEXTS.asked[text];
    const [first, ...rest] = words.replace(/C-c C-c load, C-c C-k refuse\s*$/, "").split("\n");
    const said = first.split(/(It redefines: .*)/);
    return [el("p", { class: "xe-ask" }, said[0], said[1] ? el("strong", {}, said[1]) : ""), pre(rest.join("\n"), /^@@/.test(rest[0]))];
  }

  function paint() {
    const s = state;
    if (!s) return;
    const text = [s.code, s.also, s.before].join("");
    title.textContent = ctx.steps?.[stepNow]?.title ?? "";
    lead.textContent = ctx.steps?.[stepNow]?.narration ?? "";
    says.textContent = asking ? "This is what differs from the text you approved. It is loaded only if you say so." : outcome(s);
    root.dataset.place = s.place; root.dataset.gate = s.gate; root.dataset.failed = String(s.failed);
    // The model's side.
    const wish = el("p", { class: "xe-user" }, el("b", {}, "You:"), " Write an Extension insert-date that inserts today's date");
    model.body.replaceChildren(wish);
    if (s.reached) {
      const failing = s.failed && s.reached < 3;
      const given = s.code === 1 && s.reached < 3 ? TEXTS.given["broken" + s.also + s.before] : TEXTS.given[text];
      if (s.reached === 3 && s.failed) model.body.append(el("p", { class: "xe-bad" }, "load_extension insert-date, not loaded: " + TEXTS.error));
      if (failing) model.body.append(el("p", { class: "xe-bad" }, "The model is told: " + TEXTS.error));
      model.body.append(el("p", { class: "xe-file" }, s.reached === 3 && s.failed ? "insert-date.el, the second text" : "insert-date.el"), pre(given));
    } else model.body.append(el("p", { class: "xe-none" }, "No text yet."));
    // The separate Emacs.
    const tried = s.reached < 2 ? ["Not started yet."] : s.failed && s.reached === 2 ? null : ["insert-date.el loads without an error."];
    trial.body.replaceChildren(tried ? el("p", { class: s.reached < 2 ? "xe-none" : "xe-good" }, ...tried) : el("p", { class: "xe-bad" }, TEXTS.error),
      el("p", { class: "xe-small" }, "It has the harness and your libraries. It has neither your home directory nor your open Buffers."));
    // The gate.
    you.body.replaceChildren(...(s.gate === "closed" ? [el("p", { class: "xe-none" }, s.failed ? "You are asked nothing: that text did not load." : "Nothing to answer yet."),
      el("p", { class: "xe-small" }, "Once a text has loaded in the separate Emacs, the harness asks you here. It shows all of the text, or what differs from the version you approved before, and names the functions it redefines.")]
      : s.gate === "asks" || asking ? question(s)
        : s.again ? [el("p", { class: "xe-good" }, "You ran emacs-as-harness-load-extension, saw this, and said yes."), ...question(s)]
          : [el("p", { class: s.gate === "approved" ? "xe-good" : "xe-bad" }, s.gate === "approved" ? "load_extension insert-date" : "load_extension insert-date, refused"),
            el("p", { class: "xe-small" }, "Your answer is kept in the transcript, and the model is told."), ...question(s)]));
    keys.hidden = s.gate !== "asks" && !asking;
    // In a Conversation two keys answer. The command that loads an edited file asks for yes or no in the minibuffer.
    load.replaceChildren(...(asking ? [el("kbd", {}, "yes")] : [el("kbd", {}, "C-c C-c"), " load"]));
    refuse.replaceChildren(...(asking ? [el("kbd", {}, "no")] : [el("kbd", {}, "C-c C-k"), " refuse"]));
    if (asking) you.body.append(el("p", { class: "xe-ask" }, "Load insert-date as shown? (yes or no)"));
    // After a new start the way is closed again where nothing was loaded, although the text was approved once.
    const shut = !asking && s.gate === "approved" && s.loaded === "none";
    const gate = asking ? "asks" : s.gate;
    root.dataset.gate = shut ? "shut" : gate;
    arrows.over.firstChild.textContent = ["asks", "approved", "refused"].includes(s.gate) ? "it loads" : "if it loads";
    arrows.gate.firstChild.textContent = shut ? "not loaded" : { closed: "closed", asks: "your answer", approved: "approved", refused: "refused" }[gate];
    // The running Emacs.
    const does = s.command === "no match" ? el("span", { class: "xe-none" }, "[No match]") : s.command === "error" ? el("span", { class: "xe-bad" }, TEXTS.error) : el("span", { class: "xe-good" }, "inserts " + today(s.command));
    yours.box.querySelector("small").textContent = s.restart ? "started again" : "still running";
    yours.body.replaceChildren(el("dl", {}, row("M-x insert-date", does),
      row("C-x C-s", s.save === "Emacs's" ? "saves the file" : el("span", { class: "xe-bad" }, s.saves ? "inserts the date, then saves the file" : "signals the same error, and saves nothing")),
      row("The file kept for it", { none: "none", approved: "insert-date.el, exactly as you approved it", edited: "insert-date.el, edited since you approved it" }[s.file]),
      row("At each start", s.file === "none" ? "nothing to load" : s.off ? "Extensions are off" : s.file === "edited" ? "not loaded, until you agree to the edit" : "insert-date is loaded")));
    echo.textContent = REPLY[s.said] ?? "";
    // What can be chosen now.
    go.hidden = s.answer > 0 || s.reached === 3;
    go.textContent = ["Send the message", "Load it in the separate Emacs", s.failed ? "Let the model try again" : "Ask me"][s.reached] ?? "";
    again.hidden = asking || !(s.edited && s.restart && !s.again);
    back.hidden = !s.restart;
    for (const g of groups) {
      g.set.hidden = !g.when(s);
      g.inputs.forEach((input, value) => { if (input) input.checked = s[g.id] === value; });
    }
    for (const id of PARTS) {
      panels[id].box.dataset.shown = String(id === shown);
      stops[id].setAttribute("aria-pressed", String(id === shown));
      stops[id].dataset.here = String(id === here(s));
    }
  }
  const here = s => ({ none: "model", model: "model", back: "trial", trial: "trial", you: "you", yours: "yours", refused: "you" })[s.place];

  // Keep clear of the player's own panels, whatever their size.
  function fit() {
    const box = q => { const r = document.querySelector(q)?.getBoundingClientRect(); return r?.width ? r : null; };
    const wide = innerWidth >= 960, tops = [".sd-title", ".sd-steps", ".sd-modes", ".sd-telemetry", ".sd-utils"].map(q => box(q)?.bottom ?? 0);
    const caption = document.getElementById("sd-subtitle"), open = caption?.dataset.collapsed === "false";
    const foot = Math.min(...[box(".sd-dock")?.top, open || !wide ? box("#sd-subtitle")?.top : undefined].filter(Number.isFinite), innerHeight);
    const task = innerWidth >= 640 && box("#sd-challenge"), card = wide && task;
    if (task && !wide) tops.push(task.bottom);
    lead.hidden = open;
    root.style.top = Math.round(Math.max(...tops) + 10) + "px";
    root.style.bottom = Math.round(innerHeight - foot + 10) + "px";
    root.style.left = (wide ? 28 : 12) + "px";
    // On the last step the task stands beside the heading.
    head.style.minHeight = card ? Math.round(card.height) + "px" : "";
    head.style.maxWidth = card ? Math.round(card.left - 28 - 20) + "px" : "";
  }
  function resize() {
    const k = Math.min(devicePixelRatio || 1, 2);
    canvas.width = Math.round(canvas.clientWidth * k); canvas.height = Math.round(canvas.clientHeight * k);
    fit();
  }
  resize();

  return {
    engineKind: "C",
    getRegisteredIds: () => PARTS,
    getCameraPresets: () => ["hero"],
    setFocus(ids) { for (const id of PARTS) panels[id].box.dataset.focus = String(!ids || ids.includes(id)); },
    setReveal() {},
    setCamera() {},
    // The player's reset button turns a camera back. Here it starts the step over.
    resetCamera() { studio()?.seekStep(studio().state().step); },
    setTheme(value) { theme = value; },
    resize,
    getCalloutPos(id) { const r = panels[id]?.box.getBoundingClientRect(); return r?.width ? { x: r.left + r.width / 2, y: r.top, visible: true } : null; },
    update(dt, sim, params, step) {
      if (moving) return;
      fit();
      const at = step ? ctx.steps.indexOf(step) : 0, now = at + JSON.stringify(sim);
      if (now === key) return;
      const moved = at !== stepNow || !state || here(state) !== here(sim) || state.restart !== sim.restart || state.again !== sim.again;
      if (state && here(state) !== here(sim)) {
        if (sim.place === "back") travel("model", "trial", true);
        else if (sim.reached > state.reached && sim.place !== "none") travel(here(state), here(sim));
        else if (sim.place === "yours" && state.place === "you") travel("you", "yours");
      }
      key = now; stepNow = at; state = sim; asking = false;
      if (moved) shown = sim.restart || sim.again ? "yours" : here(sim);
      paint();
    },
  };
}

globalThis.STUDIO_SCENE = { mount };
