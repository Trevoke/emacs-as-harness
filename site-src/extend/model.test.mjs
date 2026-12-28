import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { simModel } from "./model.mjs";
import { outcome, REPLY } from "./says.mjs";

const NAMES = ["code", "also", "before", "answer", "edited", "off", "restart", "again"];
const SAID = [
  ["loadedOver", "insert-date is loaded. Some of the version before may last until Emacs is started again."],
  ["loaded", "insert-date is loaded."],
  ["notLoaded", "insert-date is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you."],
  ["off", "Extensions are off from the next start of Emacs."],
  ["", ""],
];
const ways = JSON.parse(readFileSync(new URL("./trial/trial.json", import.meta.url), "utf8"));

test("the harness was taken through every way the lesson offers", () => {
  // 12 texts: approved each with 2 (as it was) + 4 (edited) endings by off; refused with an older version the same; refused without one only off and restart.
  const possible = new Set();
  for (const code of [0, 1, 2]) for (const also of [0, 1]) for (const before of [0, 1]) for (const answer of [1, 2])
    for (const edited of [0, 1]) for (const off of [0, 1]) for (const restart of [0, 1]) for (const again of [0, 1]) {
      const s = simModel({ reached: 3, code, also, before, answer, edited, off, restart, again });
      possible.add(NAMES.map(n => s[n]).join(" "));
    }
  assert.deepEqual(new Set(ways.map(w => w.way)), possible);
});

test("the model ends as the harness does, in every way", () => {
  for (const { way, first, next } of ways) {
    const params = Object.fromEntries(way.split(" ").map((v, i) => [NAMES[i], Number(v)]));
    const s = simModel({ reached: 3, ...params }), last = next ?? first;
    const error = /void: iso-date$/;
    assert.ok(first && last, way);
    if (s.command === "error") assert.match(last.command, error, way); else assert.equal(last.command, s.command, way);
    assert.equal(last.save, s.save, way);
    const date = /^hello (\d{4}-\d\d-\d\d|\d\d\.\d\d\.\d{4}|\d+ \w+ \d{4})\n?$/;
    if (s.save === "Emacs's") assert.match(last.saved, /^hello \n?$/, way);
    else if (s.saves) assert.match(last.saved, date, way); else assert.equal(last.saved, "nothing", way);
    assert.equal(last.said, REPLY[s.said] ?? "", way);
    assert.equal(last.said, SAID.find(([key]) => key === s.said)[1], way);
    assert.equal(first.tries + (next?.tries ?? 0), s.tries, way);
    assert.equal(first.questions.length + (next?.questions.length ?? 0), s.asked, way);
    assert.equal(first.errors.length, s.failed ? 1 : 0, way);
    assert.equal(last.file === "", s.file === "none", way);
    assert.equal(last.list, last.file === "" ? (params.off ? "off\n" : "") : (params.off ? "off" : "on") + "\ninsert-date\n", way);
  }
});

test("the sentence shown agrees with the harness, in every way", () => {
  const met = new Set();
  for (const { way, first, next } of ways) {
    const s = simModel({ reached: 3, ...Object.fromEntries(way.split(" ").map((v, i) => [NAMES[i], Number(v)])) }), last = next ?? first, says = outcome(s);
    const where = (words, check) => { if (words.test(says)) { check(); met.add(String(words)); } };
    where(/M-x insert-date works/, () => assert.match(last.command, /^%/, way));
    where(/fails with an error/, () => assert.match(last.command, /void/, way));
    where(/nothing was loaded/, () => assert.equal(last.command, "no match", way));
    where(/wasn't loaded/, () => assert.equal(last.command, "no match", way));
    where(/nothing is loaded/, () => assert.equal(last.command, "no match", way));
    where(/nothing to load/, () => assert.equal(last.command, "no match", way));
    where(/no such command/, () => assert.equal(last.command, "no match", way));
    where(/stays until the next start/, () => assert.notEqual(last.command, "no match", way));
    where(/version before stays/, () => assert.notEqual(last.command, "no match", way));
    where(/puts the date in the file/, () => assert.match(last.saved, /\d/, way));
    where(/nothing is saved/, () => assert.equal(last.saved, "nothing", way));
    where(/file is still there/, () => assert.notEqual(last.file, "", way));
  }
  assert.equal(met.size, 12, "a sentence was reworded, and is not checked here any more");
});

test("nothing reaches your Emacs before you approve it", () => {
  for (const reached of [0, 1, 2, 3]) for (const code of [0, 1, 2]) for (const also of [0, 1]) for (const before of [0, 1]) for (const answer of [0, 1, 2]) {
    const s = simModel({ reached, code, also, before, answer });
    if (reached < 3 || answer !== 1) assert.equal(s.loaded, before ? "first" : "none");
    if (reached < 3) assert.equal(s.asked, 0);
  }
});

test("a text that fails to load is never the one you are asked about", () => {
  const s = simModel({ reached: 3, code: 1 });
  assert.deepEqual([s.tries, s.asked, s.gate], [2, 1, "asks"]);
  assert.deepEqual([simModel({ reached: 2, code: 1 }).asked, simModel({ reached: 2, code: 1 }).place], [0, "back"]);
});

test("before you are asked, the sentence does not deny a version you approved before", () => {
  for (const reached of [0, 1, 2]) for (const code of [0, 1, 2]) for (const before of [0, 1]) {
    const s = simModel({ reached, code, before });
    if (s.loaded !== "none") assert.doesNotMatch(outcome(s), /Nothing is loaded|no such command/);
  }
});

test("a wrong or missing choice is read as none", () => {
  for (const params of [undefined, {}, { code: NaN, answer: "x" }]) assert.equal(simModel(params).loaded, "none");
  assert.deepEqual(simModel({ reached: 9, code: 9, answer: 9 }), simModel({ reached: 3, code: 2, answer: 2 }));
});
