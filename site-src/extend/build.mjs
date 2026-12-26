#!/usr/bin/env node
// Standalone HTML Studio builder for "extend-emacs" (2D Tactile Conceptual Studio).
//
//   node build.mjs [--out <page.html>] [--mode interactive|studio] [--voice|--no-voice] [--preview]
//
// It stops until evidence.json has credible sources, every number in model.mjs has an origin, the
// picture note says what is simplified, somebody has looked at the drawing, every quotation has been found in its saved source, and
// every line has been checked against its evidence.
// --preview builds a draft without that. The file says so, and the final checks refuse it.
import { createRequire } from "node:module";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { pathToFileURL } from "node:url";

// VISUALIZE names a clone of Visualize; README.txt says which commit.
if (!process.env.VISUALIZE) throw Error("Set VISUALIZE to the folder of a clone of Visualize. See README.txt.");
const manifest = pathToFileURL(resolve(process.env.VISUALIZE, "package.json"));
const { studioPage } = await import(new URL("src/studio/director.mjs", manifest));
const { readDrawing, requireResearch } = await import(new URL("src/evidence/research.mjs", manifest));
const { buildMode } = await import(new URL("scripts/lib/presentation.mjs", manifest));

const ICON = readFileSync(new URL("./icon.svg", import.meta.url), "utf8").trim();
const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = dirname(fileURLToPath(manifest));
const { buildSync } = createRequire(manifest)("esbuild");

const outArg = process.argv.indexOf("--out");
const out = outArg > 0 ? resolve(process.argv[outArg + 1]) : join(HERE, "dist", "extend-emacs.html");

// A silent request must not pick up a previously generated narration file.
const voicePath = join(HERE, "voice.json");
const evidence = JSON.parse(readFileSync(join(HERE, "evidence.json"), "utf8"));
const preview = process.argv.includes("--preview");
const saved = join(HERE, ".sources");
function research(work) {
  try {
    const { problems, warnings, drawing } = requireResearch(evidence, { preview, snapshots: existsSync(saved) ? saved : undefined, ...work });
    if (work) for (const w of warnings) console.error("Reminder. " + w);
    if (work && problems.length) console.error("Still needed for the finished build:\n" + problems.map(p => "  - " + p).join("\n"));
    if (evidence.draft === true && !preview) throw new Error("Finish evidence.json and remove draft, or pass --preview.");
    return drawing;
  } catch (err) {
    console.error(err.message);
    process.exit(1);
  }
}
research();
const muted = process.argv.includes("--no-voice") || (false && !process.argv.includes("--voice"));
const VOICE = !muted && existsSync(voicePath) ? JSON.parse(readFileSync(voicePath, "utf8")) : null;

const modelSrc = readFileSync(join(HERE, "model.mjs"), "utf8");

const bundleRes = buildSync({
  entryPoints: [join(HERE, "scene.mjs")],
  bundle: true,
  write: false,
  format: "iife",
  platform: "browser",
  target: ["es2022"],
  minify: true,
  loader: { ".css": "text" },
  nodePaths: [join(REPO_ROOT, "node_modules")],
});
const engineBundle = bundleRes.outputFiles[0].text;

const STEPS = [
  { tab: "You ask", title: "You ask for something Emacs does not do yet", focus: ["model", "yours"], sim: { reached: 0, code: 1 },
    narration: "You ask, in any Conversation, for a command that inserts today's date. Your Emacs has no such command yet. Send the message, and follow the text from there." },
  { tab: "The text", title: "The model writes it as an Extension", focus: ["model"], sim: { reached: 1 },
    narration: "The model answers with an Extension: one file of Emacs Lisp, given whole, by its name and its text. So far it is only text. Choose whether the model writes one that works, or one that breaks." },
  { tab: "Elsewhere", title: "A separate Emacs loads it first", focus: ["trial"], sim: { reached: 2, code: 1 },
    narration: "The harness loads the text in a separate, confined Emacs. Where it signals an error there, the model gets the error and tries again, and you are asked nothing. This shows that a text loads, not that it does what you want." },
  { tab: "You read", title: "You see the text, and what it redefines", focus: ["you"], sim: { reached: 3, before: 1, also: 1 },
    narration: "Once a text loads there, you are asked. You see all of it, or only what differs from the version you approved before. A function it redefines, without having defined it, is named, such as save-buffer, which saves your files." },
  { tab: "You decide", title: "Approve, and it is loaded; refuse, and it is not", focus: ["you", "yours"], sim: { reached: 3, answer: 1 },
    narration: "You approve, and the Extension is loaded into the Emacs you are using, with no restart. Refuse it, and nothing is loaded. Either way your answer is kept in the transcript, and the model is told." },
  { tab: "Next start", title: "It is loaded again, while its file is what you approved", focus: ["yours"], sim: { reached: 3, answer: 1, restart: 1 },
    narration: "At each start of Emacs the Extension is loaded again, where its file is exactly the text you approved. Edit the file and start again: it is not loaded, until you have the edit shown to you and agree to it." },
  { tab: "The limit", title: "What the harness cannot promise", focus: ["yours"], sim: { reached: 3, also: 1, answer: 1 },
    narration: "An approved Extension can do anything Emacs can. This one now puts the date in every file you save. The harness named save-buffer when it asked you, and cannot judge whether you want that. You can start Emacs again without Extensions.",
    tryOut: {
      prompt: "You approved this one, and leave its file alone. Get back to an Emacs that saves your files as before. Two choices do it.",
      checkSrc: "(s) => s.answer === 1 && s.off === 1 && s.restart === 1 && s.loaded === 'none'",
      successText: "Extensions are off, and Emacs was started again. None is loaded, and the file is still there.",
    } },
].map((s, step) => ({ step, accents: null, reveal: null, camera: { preset: "hero", zoom: 1 }, callouts: [], tryOut: null, ...s }));

const choice = (id, label, states) => ({ id, label, min: 0, max: states.length - 1, step: 1, unit: "", states, hidden: true });
const PAGE = {
  title: "How you extend your running Emacs with an LLM",
  shortTitle: "Extend your Emacs",
  about: "One Extension, from a request to each start of Emacs",
  // The scene shows the choices itself, beside what they change. The player needs one preset to start from.
  variants: [{ name: "start", label: "From the start", defaults: { reached: 0, code: 0, also: 0, before: 0, answer: 0, edited: 0, off: 0, restart: 0, again: 0 } }],
  controls: [
    choice("reached", "How far it has come", ["asked for", "written", "tried elsewhere", "offered to you"]),
    choice("code", "The text the model writes", ["works", "breaks as it loads", "breaks when used"]),
    choice("also", "It also redefines save-buffer", ["no", "yes"]),
    choice("before", "A version you approved before", ["none", "one"]),
    choice("answer", "Your answer", ["none yet", "load", "refuse"]),
    choice("edited", "Its file, later", ["left alone", "edited by you"]),
    choice("off", "Extensions", ["on", "turned off"]),
    choice("restart", "Emacs", ["still running", "started again"]),
    choice("again", "The edited file", ["not shown to you", "shown, and you agreed"]),
  ],
  telemetry: [
    { id: "tries", label: "Tries", formatSrc: "(s) => String(s.tries)" },
    { id: "asked", label: "Asked you", formatSrc: "(s) => String(s.asked)" },
    { id: "loaded", label: "insert-date", formatSrc: "(s) => s.loaded === 'none' ? 'not loaded' : s.loaded === 'yours' ? 'your edit' : s.before && s.loaded === 'first' ? 'version before' : 'loaded'" },
  ],
};

// What the player gets wrong for a silent page of text, and what a page of its own needs.
function dress(page) {
  const swap = (from, to) => { if (!page.includes(from)) throw Error("The player changed. Not found: " + from.slice(0, 60)); page = page.replaceAll(from, () => to); };
  const licence = [readFileSync(join(REPO_ROOT, "LICENSE"), "utf8").trim(), "The fonts Manrope and IBM Plex Mono are under the SIL Open Font License 1.1, https://openfontlicense.org"].join("\n\n");
  swap("<!doctype html>\n", "<!doctype html>\n<!--\nMade with Visualize 5.0.0, https://github.com/Aaryan1524/Visualize, whose player is in this file.\n\n" + licence + "\n-->\n");
  swap("</title>", '</title>\n<meta name="description" content="Follow one Extension from your request to each start of Emacs: break its code, refuse it, edit its file, or turn Extensions off, and see what the harness does.">\n<link rel="icon" href="data:image/svg+xml,' + encodeURIComponent(ICON) + '">');
  // The two display fonts are not used here.
  page = page.replace(/@font-face \{\s*font-family: "Studio (?:Script|Serif)";[^}]*\}/g, "");
  // Without a voice, a step of the guide lasted 5.5 seconds whatever its length. Give the time to read it.
  swap("Number(clip?.duration) || 5.5", "Math.max(6, (STEPS[state.step]?.narration ?? '').split(/\\s+/).length / 2.5)");
  swap("Use the presets or Tune sliders below — verified live.", "Use the choices under the picture. The page checks it.");
  // Open in the reader's own colours, as the page that links here does.
  swap('window.addEventListener("hashchange", function', 'if (matchMedia("(prefers-color-scheme: dark)").matches) STUDIO_CONFIG.themeDefault = "dark";\nwindow.addEventListener("hashchange", function');
  swap('Back to model', 'Back to the lesson');
  swap('<div class="sd-brand">', '<div class="sd-brand"><a class="xe-home" href="../#extend">← emacs-as-harness</a>');
  return page;
}

const drawing = research({ model: modelSrc, steps: STEPS, page: PAGE, scene: readDrawing(join(HERE, "scene.mjs")) });

const html = dress(studioPage({
  preview: preview || evidence.draft === true,
  drawing,
  hint: "",
  sceneId: "extend-emacs",
  engine: "C",
  mode: buildMode(process.argv, "interactive"),
  muted,
  themeDefault: "light",
  ...PAGE,
  evidence: evidence.draft === true ? null : evidence,
  steps: STEPS,
  voice: VOICE,
  modelSrc,
  engineBundle,
}));

mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, html);
console.log(`Built ${out} (${(Buffer.byteLength(html) / 1024).toFixed(1)} KB)`);
