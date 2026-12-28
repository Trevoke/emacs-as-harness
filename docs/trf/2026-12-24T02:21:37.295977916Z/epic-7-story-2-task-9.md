---
carried-out: fff15f6
---

QA.org, the site, and the lesson say what the harness does now. No code and no record changes.

It comes after epic-7-story-2-task-8.md, is the last of the user story, and rests on 0998efc, whose code is that of 0e07a6b with its tests. The rules of epic-6-story-1-task-6.md hold: no mark and no word of the user changes; an item they ticked keeps its words and its tick, and gets a line "Now:" without a box under it; nothing is ticked for them; no capture is edited by hand.

TRF-99 was accepted since. It is not carried out here: what QA.org and the site say of resuming, of the transcript, and of no Project stays, with the records named there, and changes with that work.

## What was looked at first

- Tried at 396e197, in throwaway Emacsen with a made-up provider: an answer as it comes, thinking opened and closed meanwhile, a stop, a quit, a connection that ends, both sides of the time limit, a refusal to stream with the setting on and off, the three pictures of step 6, and four of the 240 ways of the lesson. The wordings below were seen there, but for those of a resume, which rest on **UI-153: The view of one Conversation** and the test that ends an Emacs while models write.
- The whole repository was searched for text that says an answer comes at once or whole. Two places do: QA.org, "An answer comes whole, not word by word." with the wish "an answer that appears as it is written", and `site/index.html`, "Answers come whole, not word by word." README.md, extensions-guide.md, docs/vision.org, the docstrings, and the tests say nothing of it, so there is nothing to do in them. There is no test of that name: the sentence is the QA item's.
- **ADR-15: Use what Emacs and its packages have before writing our own**: the made-up providers of step 2 need Emacs alone, with `make-network-process` as a server. The pictures and the lesson have their tools already (steps 6 and 8).

Not tried: the build of the lesson, all 240 ways, a resume in the view, and the items of step 2 that need the user's own model.

## Who can do what

| Steps | Files | Who |
|---|---|---|
| 1 to 5 | QA.org | the builder |
| 6 | captures in the scratchpad only | another agent, beside the builder |
| 7 | `site/index.html`, `site/style.css` | the builder, once step 6 is there |
| 8 and 9 | `site-src/extend/`, `site/extend/index.html` | another agent, beside the builder: no file is shared |
| 10 | evidence of the lesson | a fresh agent that made nothing of the lesson, after step 9's draft |
| 11 | all | the builder |

Steps 6 and 8 each start Emacsen, so they come one after the other. Two commits: QA.org and the site's page, then the lesson with the sentence that dates it.

## Steps

### QA.org

1. "How to use this file". The key table's TAB row says that it opens or closes the thinking too. (**UI-153: The view of one Conversation**, "which TAB with point on it opens and closes".)

2. A new section after "New since your first round", which stays as it is, since the user has ticked nothing in it: "An answer as it is written", with its count, "How it feels", and "Feedback:" as the others have, and as its records UI-153, UI-156, BR-87, DD-26, and DD-27.
   - First, a block of Emacs Lisp to paste into *scratch* and run with M-x eval-buffer. The user wrote that failures are hard to try without having them made, and this makes them. It adds five providers to `emacs-as-harness-providers`, served by that Emacs itself on 127.0.0.1: "slow" writes for 20 seconds, "cut" ends the connection after three pieces, "silent" says no more after three, "mute" never says anything, and "refuses" answers with an error where it is asked to stream, and whole where it is not. C-u M-x emacs-as-harness-start-conversation offers them. One that works is `made-up-providers.el` in the scratchpad, folder `plan-9`; take it from there.
   - ★ Their own model, a long answer → the text appears as it is written, and with point in the field its end stays in sight; scrolled up, the view stays still. (**UI-153**, "A message of the model is shown as it is written" and "The view follows the newest text".)
   - ★ "▸ Thinking" over the answer, where the model gives it → TAB opens it, more comes into it, TAB closes it. (**UI-153**, case 10.)
   - Write the next message while the answer comes → neither the text nor point moves. (**UI-153**, "What comes moves neither point".)
   - ★ "slow", and C-c C-k in the middle → "Stopped: [first message]", what came stays, with "Cut off here." under it. Then a further message to their own model stopped in the same way → it goes on from what it had written. (**BR-87: A model's message counts only once it is whole**, Example 2; **UI-153**, case 11; **UI-139: The reply once a Conversation is stopped**.)
   - "slow", and C-x C-c in the middle; start again, and resume → what had come is there, over "Cut off here.", and the status is "failed". The made-up providers are gone then: paste the block again before the resume. (**BR-87**, Example 5; **UC-101: Get the model's answer in a Conversation**, Extension 1e.)
   - "cut" → "The answer was cut off: the connection ended." (**UI-156: The reply where the model provider gives no answer**, case 11.)
   - `emacs-as-harness-provider-seconds` at 5: "silent" → "The answer was cut off: nothing came for 5 seconds."; "slow" → it comes to its end all the same, since each piece starts the time again. Back to 600. (**DD-27: Provider time limit defcustom**; **UI-156**, case 11.)
   - "refuses" → "The model provider did not answer: HTTP 400: no streaming here." With `emacs-as-harness-streaming` nil, a further message → "Here I am, whole." Back to t. (**DD-26: Streaming defcustom**.)
   - Ask about one file → its one line stays as it is, and does not fold. (**UI-153**, case 8, "where only one could, it stays as it is".)
   - Refuse a change to Emacs, start the copy again, and resume → its line still ends in ", refused". (**UI-153**, case 14.)

3. Items there are.
   - "Ask for a long answer", ticked: "Now: it appears as it is written." under it.
   - "Close Emacs while a model works", ticked: "Now: what it had written is kept, over "Cut off here."" (**BR-87**, Example 5.)
   - The user's Feedback on streaming and on thinking: a State line under it, "State: built, for you to try: An answer as it is written."
   - "When something goes wrong", the item with `provider-seconds` at 1, not ticked: a server that begins within the second now answers, so it is tried with "mute", at 5 → "The model provider did not answer: no answer in 5 seconds." It says where the block with "mute" is. (**DD-27**; **UI-156**, case 4.)
   - "Write your own Tool, and follow events", the item on *my log*, not ticked: writing comes too, many times. (**IO-116: The events an Extension can follow**, Each field: type, and the paragraph on the writer.)

4. "Every setting": a row for `streaming`, whether an answer is asked for in pieces, default t, to turn off for a provider that refuses; `provider-seconds` is how long to wait while nothing comes; "all twelve" becomes "all thirteen"; DD-26 among the records. (**DD-26**; **DD-27**.)

5. "Known, and left for later": the wish for an answer that appears as it is written goes, being built. One comes in its place under "Not built": sending a provider its model's own thinking back, which DeepSeek asks for with Tools. (epic-7.md, "Left for later", agreed with the record keeper.) The count stays 26.

### The site

6. The three pictures of a view, taken from the harness itself with a scripted provider, as their captions say. In the scratchpad, `site-work/` has the tools and the scripts of the old ones (`env.sh`, `model.py`, `build.py`), and `plan-9/q2.py` and `q3.py` drive the harness as it is now to each of the three; those showed:
   - "Count a word with a hyphen": "▸ Thinking", "▸ 4 Tools used", the command that failed with "exit 1" in its place, "▸ 2 Tools used", and the last answer. At 96 columns no line of a Tool wraps. The Project is `tally` at its first commit; at its last one the edit is done already.
   - "Write an Extension insert-date": the text that was "not loaded: Symbol's value as variable is void: iso-date", then "Load insert-date into this Emacs?" over the second.
   - "Set fill-column to 100 everywhere": "Change this Emacs?" over "fill-column in every Buffer without its own value: 70 → 100".

   Before each message, look that the Conversation's Project is the made-up one. The mode line and the screen show no address, user name, or home path. The other pictures stay: the list, the review, and the real run have not changed. (**UI-153**; **UI-152: The question before the running Emacs is changed**; **UI-149: The question before an Extension of one file is loaded**.)

7. `site/index.html` and `site/style.css`.
   - The three captures take the place of the old ones, each with its `aria-label` and mode line. Their bars, names, and backgrounds become classes in `style.css`, with the colours for light and for dark that the record recommends; `build.py` knows only the old ones. (**SG-2: Colours of the view of a Conversation**, Recommended.)
   - The caption of the first says that the lines of Tools fold, and that the one that failed stays in sight, in place of "The line after each Tool says what it did." (**UI-153**, case 8 and "Three kinds of line do not fold".)
   - In "Why inside Emacs", at the paragraph on a Conversation as a Buffer: the answer appears as it is written, and the model's thinking, where the server gives it, is folded into one line above. (**UI-153**.)
   - "Answers come whole, not word by word." goes from "Not there yet".
   - "They were taken before 27 December 2026, when the view of a Conversation got the looks it has now." goes.
   - "It shows the harness of 26 December 2026.", at the link to the lesson, gets the day of the new trial, in the commit of step 9.

### The lesson

8. The trial again. In the four ways tried only the question's words differ from the trial at 8e307eb: its first line is two, and `trial.json` no longer has a last line of keys. The model of the lesson stays as it is.
   - `trial/trial.el`: `trial-again` no longer takes a last line off the question.
   - Then `trial/run.sh`, with HARNESS a copy of the commit that is named afterwards, and `texts.mjs`, and the tests of the model. One Emacs takes up to a second or so, and there are up to two for each of 240 ways. Not across midnight, since "saves" quotes the day.

9. The words that rest on it, and a draft.
   - `scene.mjs`, `question`: the first two lines are the question, "It redefines:" is found in the second, and the pattern that takes the last line off goes. (**UI-149**, its words and case 2.)
   - `evidence.mjs`: the revision in its two places; the day in `accessed`, `recheckBy`, the last of the limits, and the passage of "saves"; UI-149 of TRF-92 as a source of its own, with the words "It can do anything Emacs can." quoted from there in "limit", and UI-135 out of TRF-87, which keeps the rest; and in the note on "You, the gate", that C-c C-c goes to the question and shows all of it before it loads, in place of the wait. (**UI-149**; **UI-152**.)
   - `README.txt`: the revision, the day, and TRF-92 among the records quoted.
   - The clone of Visualize at the commit README.txt names, with its dependencies, is still in the scratchpad, `lesson/visualize`, and Node 24 is on this machine: nothing need be fetched. A draft with `--preview`, outside the repository.

10. A fresh agent reads each line of the lesson against its evidence, the records, and the code, and compares the picture with its note at each step. It gets the sources and the draft, and no word on what was changed. What it finds is mended first; then the reading and the look are recorded, and the page is built and checked, as README.txt has it under "REBUILD". The page is not changed by hand.

### At the end

11. Look at it.
   - `git diff` of QA.org: every line taken away is one that steps 1 to 5 name.
   - QA.org in a throwaway Emacs: the block of step 2 runs as it is pasted, the headings fold, boxes can be ticked in a copy, and the counts are right.
   - `site/index.html` and the lesson once in a browser, light, dark, and narrow.
   - A search of all changed files, `trial.json` and `texts.json` among them, for an address, a user name, and a home path.
   - `elk test` once. No test is written: no code changes, and no test covers these files.
   - Nothing is pushed: `site/` goes public with a push, and that is the user's to direct.

## What of TRF-95 to TRF-98 is left

Nothing was found. Each of their records that stands is cited in the code and in the tests. The cases, examples, and fields that TRF-95 to TRF-98 brought were looked up one by one among those citations and in the code; the tests themselves were not judged again, which is the reviews' work. BR-87, Example 5, is held by `raw-api-start-keeps-what-came-as-emacs-is-quit`, which cites UC-101, Extension 1e. What stands under "Known, and left" in the plans of this epic goes against none of these records.

IO-102, IO-121, IO-124, UC-95, UC-101, UI-59, UI-65, and UI-111 are cited and no longer stand: TRF-99 has their successors.

## Known, and left

- QA.org has no items for `"[operation]", no such Tool`, for ', may have changed', or for the Buffers that may hold passwords: a model cannot be brought to them reliably. The tests hold them. (**UI-153**, cases 12 and 13; **BR-89: read_buffer reads Emacs buffers and refuses undeclared operations**.)
- The try-out copy that QA.org starts must have this version of the harness before the user tries the new section. It is no file of the repository.
