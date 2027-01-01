#!/usr/bin/env node
// Write evidence.json: what each line of the lesson rests on. The marks of the skill's own checks are kept.
import { createHash } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
const at = name => new URL(name, import.meta.url), file = at("evidence.json");
const was = existsSync(file) ? JSON.parse(readFileSync(file, "utf8")) : {};
const hash = id => createHash("sha256").update(readFileSync(at(id === "trial" ? "trial/trial.json" : "../../docs/proposals/" + id.toUpperCase() + ".txt"), "utf8").normalize("NFC").replace(/\s+/g, " ").trim()).digest("hex");
// The commit the trial was run at, and the day of the trial and of the reading.
const COMMIT = "aa1babc", DAY = "2026-12-28";
const later = new Date(DAY); later.setUTCMonth(later.getUTCMonth() + 6);
const day = { accessed: DAY, recheckBy: later.toISOString().slice(0, 10) };
const inWords = new Date(DAY).toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });
const record = (n, records, about, read = day) => ({ id: "trf-" + n, title: `emacs-as-harness · Proposal TRF-${n}, agreed to`, url: `https://github.com/Trevoke/emacs-as-harness/blob/congruence/docs/proposals/TRF-${n}.txt`,
  location: records, type: "artifact", publisher: "The emacs-as-harness project", why: "The project's own records, which say what the harness does. " + about, ...read });
const sources = [
  record(89, "UC-98: Have a model write an Extension of one file; UI-144: The command that loads an Extension's file as it is now", "This one holds the use case the lesson follows."),
  record(94, "UI-152: The question before the running Emacs is changed", "This one holds what each press of C-c C-c does."),
  record(92, "UI-149: The question before an Extension of one file is loaded", "This one holds the words you are asked with."),
  record(87, "IO-96, IO-97, IO-98: the separate Emacs, the kept files, the list; UI-134: the reply", "This one holds what the harness replies, and the files it keeps."),
  record(63, "BR-66: The user is told what an Extension redefines; UI-96: The command that turns Extensions off", "This one holds what is named before you approve."),
  record(24, "BR-31, BR-28: what an Approval covers; ADR-12, ADR-13: why a separate Emacs, and why a start without Extensions", "This one holds the rules and the reasons."),
  record(114, "UC-112: Have a model write an Extension of one file", "This one holds where the model can be asked for one.", { accessed: "2027-01-01", recheckBy: "2027-07-01" }),
  { id: "trial", title: "The harness taken through the 240 ways of this lesson", location: "site-src/extend/trial/trial.json in the project's repository", revision: COMMIT,
    type: "artifact", publisher: "The emacs-as-harness project", why: "The code itself was run at commit " + COMMIT + ", with a script in the model's and the user's place. It shows what the harness said and what each Emacs did.", ...day },
];
for (const s of sources) {
  const old = was.sources?.find(o => o.id === s.id);
  s.sha256 = hash(s.id);
  if (old?.verified && old.sha256 === s.sha256) s.verified = old.verified;
}
const sourced = (id, steps, text, passages, basis) => ({ id, kind: "sourced", steps, text, sources: Object.keys(passages), passages, ...(basis ? { basis } : {}) });
const observed = (id, steps, text, passage, basis, more = {}) => ({ id, kind: "observed", steps, text, sources: ["trial"], passages: { trial: passage }, basis, ...more });
const claims = [
  sourced("ask", [0], "You ask in a Conversation for a Project for Emacs to do something new.", { "trf-114": "The user asks, in a [[UL-1][Conversation]] for a [[UL-22][Project]], for Emacs or the harness to do something new." }, "UC-112, the trigger."),
  sourced("text", [1], "The model gives one file, whole, by its name and its text.", { "trf-89": "of one file whole, by its name and its text." }, "UC-98, step 1."),
  sourced("untouched", [0, 1, 2, 4], "Your running Emacs changes only by a text you approved.", { "trf-89": "The running Emacs changes only by the text the user approved." }, "UC-98, the minimal guarantee."),
  sourced("elsewhere", [2, 3], "The harness loads the text in a separate, confined Emacs first.", { "trf-89": "The harness loads it in a separate Emacs, without error.", "trf-87": "it can write only to temporary files of its own, and can read the libraries the running Emacs has." }, "UC-98, step 2, and IO-96. Its own temporary files are all it can write."),
  sourced("retry", [1, 2], "Where the text does not load there, the model gets the error and you are asked nothing.", { "trf-89": "The harness gives the model the error, and asks the user nothing; back to step 1." }, "UC-98, extension 2b."),
  sourced("loads-only", [2], "The try shows that a text loads, and no more.", { "trf-87": "has loaded where the command ends by itself, without an error, and has provided the feature of its name." }, "The record asks that the file loads and provides its feature. It asks nothing about what a command does when it is used."),
  observed("faulty", [1, 2], "A text that signals an error only when its command is used is loaded in the separate Emacs, offered to you, and breaks when you use it.", '"command":"Symbol’s value as variable is void: iso-date"', "In the way 2 0 0 1 0 0 0 0 the harness asked, loaded the text, and M-x insert-date then signalled: Symbol’s value as variable is void: iso-date."),
  sourced("shown", [3], "You see the whole text, or what differs from the version you last approved, with the functions it redefines.", { "trf-89": "The harness shows the user its text, or what differs from the version they last approved, with the functions it redefines", "trf-63": "the harness names each function it redefines or advises that it did not define" }, "UC-98, step 3, and BR-66."),
  observed("named", [3, 6], "The question about this text names save-buffer.", "It redefines: save-buffer.", "The harness wrote this question about the text in the lesson."),
  sourced("first-press", [3], "C-c C-c first only goes to the question.", { "trf-94": "Point is not on the question: it goes to the first line of the question, and does nothing else" }, "UI-152, the first step."),
  sourced("last-press", [3], "On the question, C-c C-c shows the rest where it is not all in sight, and approves only once it has been.", { "trf-94": "it shows the next part, scrolling to the start, or, once that has been in sight, on by a window. The end counts as in sight only once the start has been, so that C-c C-c passes over nothing of a long question. - Point is on the question, and both have been in sight, wherever the window is then: it approves." }, "UI-152, the second and third step."),
  sourced("answered", [4], "Once you have answered, the Conversation has the line load_extension insert-date.", { "trf-92": "gives a change is 'load_extension [Extension]', with ', refused' or ', failed' after it as there." }, "UI-149. That the question itself goes then is read from the code of the view at commit " + COMMIT + "."),
  sourced("approve", [4], "Once you approve, it is loaded into the running Emacs, its file is kept, and the model is told.", { "trf-89": "into the running Emacs, keeps its file, lists it to be loaded when Emacs starts, keeps the Approval in the canonical Org transcript, and tells the user and the model.", "trf-24": "into the running Emacs only where the user approved those exact files, and they loaded without error in a separate Emacs." }, "UC-98, step 4, and BR-31."),
  sourced("refuse", [4], "A refusal is kept and given to the model, and Emacs is not changed.", { "trf-89": "The harness keeps the refusal in the canonical Org transcript, and gives it to the model; the use case fails without changing Emacs." }, "UC-98, extension 4a."),
  sourced("again", [5], "At each start the Extension is loaded where its file is exactly the text you last approved.", { "trf-89": "listed whose file is exactly the text the user last approved." }, "UC-98, step 5."),
  sourced("edited", [5], "An edited file is not loaded until you have seen the edit and agreed.", { "trf-89": "The harness does not load it, tells the user, and loads the others.", "trf-87": "is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you." }, "UC-98, extension 5b, and UI-134, case 15."),
  sourced("limit", [6], "An approved Extension can change any function, and nothing in Emacs would stop it.", { "trf-24": "can change any function, the harness's own included. Emacs has no boundary that would stop it, and most changes to a running Emacs cannot be reliably taken back.", "trf-92": "It can do anything Emacs can." }, "ADR-13, the context, and UI-149, the words of the question."),
  observed("saves", [6], "With this Extension loaded, saving a file runs its save-buffer.", '"save":"the Extension\'s","saved":"hello ' + DAY, "In the way 0 1 0 1 0 0 0 0, the Emacs that loaded the text reported save-buffer as the Extension's, and a new file saved there held the date after what was typed."),
  sourced("way-out", [6], "Extensions can be turned off from the next start of Emacs, and the harness starts without them.", { "trf-63": "it holds from the next start of Emacs until the user runs it again.", "trf-24": "so that Emacs can start with the harness and without them." }, "UI-96, and ADR-13, the decision."),
  { id: "off-and-again", kind: "simulated", steps: [6], when: "success", text: "With Extensions off and Emacs started again, none is loaded and the file is kept.",
    basis: "The model and the harness agree in all 240 ways. An edited file loaded by the command afterwards is the one exception, and the task does not take it. Both choices are needed: turned off alone, the Extension stays until the next start; started again alone, it is loaded again.",
    checks: [{ field: "answer", eq: 1 }, { field: "off", eq: 1 }, { field: "restart", eq: 1 }, { field: "loaded", eq: "none" }] },
  { id: "counts", kind: "simulated", steps: [2], when: "preset", text: "A text that breaks as it loads was tried once and asked about never.",
    basis: "One failed try, and no question, by extension 2b of UC-98.", checks: [{ field: "tries", eq: 1 }, { field: "asked", eq: 0 }, { field: "loaded", eq: "none" }] },
];
const start = { reached: 0, code: 0, also: 0, before: 0, answer: 0, edited: 0, off: 0, restart: 0, again: 0 };
const one = (id, claim, step, params, checks, basis, more = {}) => ({ id, claim, step, variant: "start", params: { ...start, ...params }, basis, checks: Object.entries(checks).map(([field, eq]) => ({ field, eq })), ...more });
const cases = [
  one("breaks-as-it-loads", "counts", 2, { reached: 2, code: 1 }, { tries: 1, asked: 0, loaded: "none" }, "UC-98, 2b: the model gets the error, the user is asked nothing."),
  one("off-then-started", "off-and-again", 6, { reached: 3, also: 1, answer: 1, off: 1, restart: 1 }, { off: 1, restart: 1, loaded: "none", save: "Emacs's", file: "approved" }, "UC-98, 4c, and IO-98: none is loaded where the switch is off.", { accepted: true }),
  one("off-alone", "off-and-again", 6, { reached: 3, also: 1, answer: 1, off: 1 }, { off: 1, restart: 0, loaded: "first", save: "the Extension's" }, "UI-96: it holds from the next start.", { accepted: false }),
  one("edit-loaded-after", "off-and-again", 6, { reached: 3, also: 1, answer: 1, edited: 1, off: 1, restart: 1, again: 1 }, { off: 1, restart: 1, loaded: "yours", save: "the Extension's" }, "UI-144: the command loads the file as it is now, once you agree.", { accepted: false }),
  one("started-alone", "off-and-again", 6, { reached: 3, also: 1, answer: 1, restart: 1 }, { off: 0, restart: 1, loaded: "first", save: "the Extension's" }, "UC-98, step 5: the file is the approved text, so it is loaded.", { accepted: false }),
];
const c = (title, narration, more = {}) => ({ title, narration, ...more });
const coverage = [
  c(["ask"], ["ask", "untouched"]), c(["text"], ["text", "untouched", "retry", "faulty"]), c(["elsewhere"], ["elsewhere", "retry", "loads-only", "faulty"]),
  c(["shown"], ["elsewhere", "shown", "named"]), c(["approve", "refuse"], ["approve", "refuse", "untouched"]), c(["again"], ["again", "edited"]),
  c(["limit"], ["limit", "saves", "named", "way-out"], { prompt: ["saves", "way-out"], success: ["off-and-again"] }),
];
const numbers = { 3: { chosen: "The last of the four places a text can be in this lesson. The places are counted from 0." } };
const picture = { parts: [
  { part: "model", label: "The model", shows: "The Conversation with your message, the text the model gives, and the error it gets back.", claims: ["text", "retry"], simplified: "A script stood in for the model. A real one words its texts itself, and may fail more often than once." },
  { part: "trial", label: "The separate Emacs", shows: "An Emacs apart from yours, with a dashed edge, that loads the text first.", claims: ["elsewhere"], simplified: "It has no window in life. It runs without a screen, and says only how the load went." },
  { part: "you", label: "You, the gate", shows: "The question as the harness writes it, between the two Emacsen, with load and refuse.", claims: ["shown", "first-press", "last-press", "answered"], simplified: "The question really stands in the Conversation, inside the Emacs you are using. It is drawn apart because nothing passes without your answer. C-c C-c there first goes to the question, then shows the rest where it is not all in sight, and only then loads. Once you answer, the question goes and only its first line here stays; the picture keeps the text for you to read. The edited file is shown in a Buffer of its own, and yes or no is typed in the minibuffer." },
  { part: "yours", label: "The Emacs you are using", shows: "What two commands do in your Emacs now, which file is kept, and what the echo area says.", claims: ["approve", "again"], simplified: "Four facts stand for a whole Emacs." },
] };
const limits = [
  "One made-up Extension, insert-date, stands for any. The texts were written for this lesson, and the harness was run on each of them.",
  "The run of the harness shows what is loaded, asked and said in the echo area. That an answer is kept in the transcript and given to the model rests on the records alone.",
  "No key was pressed in that run, and no view of a Conversation was opened: the script gave each answer. A refusal was a load not made, and the yes to an edited file was put in by the script. What the harness does with a refusal rests on the records.",
  "Left out: an error while the text is loaded into your own Emacs, a try that takes more than its time, and a system without bubblewrap, on which nothing can be tried and so nothing is loaded.",
  "The harness names what a text redefines as it loads. What a command of it redefines later, when it is run, is not named. Of more than 20 functions the first 20 are named, and the rest counted.",
  "At a start Extensions are loaded by one line that you put in your init file. The lesson takes it to be there.",
  `The records and the code change. This is how they stood on ${inWords}.`,
];
writeFileSync(file, JSON.stringify({ version: 2, sources, limits, claims, coverage, cases, numbers, picture: { ...picture, ...(was.picture?.looked ? { looked: was.picture.looked } : {}) }, ...(was.trace ? { trace: was.trace } : {}), ...(process.argv.includes("--draft") ? { draft: true } : {}) }, null, 2) + "\n");
