#!/usr/bin/env node
// Take the words the lesson shows from what the harness itself said: trial/trial.json -> texts.json
import { readFileSync, writeFileSync } from "node:fs";
const here = name => new URL(name, import.meta.url);
const texts = { given: {}, asked: {}, askedAgain: {}, kept: {}, error: "", signalled: "" };
for (const { way, first, next } of JSON.parse(readFileSync(here("trial/trial.json"), "utf8"))) {
  const [code, also, before, answer, edited, off, restart, again] = way.split(" ").map(Number);
  const text = [code, also, before].join("");
  texts.asked[text] = first.questions[0];
  // The same error twice: the separate Emacs prints it with a straight quote, the running one shows a curly one.
  if (code === 1) texts.error = first.errors[0];
  if (code === 2 && /void/.test(first.command)) texts.signalled = first.command;
  if (answer === 1 && !edited) texts.given[text] = first.file;
  if (again) texts.askedAgain[text + answer] = (next ?? first).questions.at(-1);
}
// The first text of code 1 is never kept. It is the one of code 0, with iso-date in place of the form.
for (const key of Object.keys(texts.given)) if (key[0] === "1") texts.given["broken" + key.slice(1)] = texts.given[key].replace(/(insert-date-format) "[^"]*"/, "$1 iso-date");
delete texts.kept;
writeFileSync(here("texts.json"), JSON.stringify(texts, null, 1) + "\n");
