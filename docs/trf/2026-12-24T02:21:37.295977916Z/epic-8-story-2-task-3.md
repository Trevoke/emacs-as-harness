---
carried-out: 62ef452, b2a72da, 18b624e, a1a72a8
---

A message's text and the thinking stand in an example block, and each Tool call and Approval has a heading, so that Org runs nothing a transcript holds.

It is TRF-105 (`docs/proposals/TRF-105.txt`), comes after epic-8-story-3-task-1.md, and goes before the copies in use are brought to this version and before the site is published. No copy in use has transcripts in the form of task 2.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** A changed copy of today's code, GNU Emacs 31.1, Org 9.8.7:

- `org-escape-code-in-string` with the block does all but one thing. Tables, calls, macros, links, pictures, and diary lines are nothing to Org in a block, so `emacs-as-harness--formula-row-p` and the rows and the search for "]{" in `emacs-as-harness--map-commas` go. What is left for us is the comma after `src`: Org colors `src_NAME{` and `src_NAME[` in a block too, and calls NAME-mode for it.
- `org-unescape-code-in-string` still fails at a line of 300,000 commas ("Stack overflow"). Our one `replace-regexp-in-string` in its place stays, and read 2,000,000.
- 44 pieces of text that Org takes something in, by 27 ways each: bare, 27 of them ran Lisp, asked to, or reached for a file or a page elsewhere; in the block, none. With all of them in a text, the thinking, `buffers`, a Tool call, and an Approval of one transcript, opening, exports, `org-babel-execute-buffer`, and pictures ran nothing. Eight of them were tried by the keys at each place: only C-c C-o did something, see "Known, and left".
- In drawers one after another, as today, with `src_` out of them, a call that names a file, a macro, and a picture were still taken. Under a heading each, none was. So `call_` needs no guard of its own, and `t27/5-call.diff` no place in the code.
- 200,000 made-up texts came back the same, with no line that begins with a star. 100,000 were written as by the record's rule put as one regexp.
- An old transcript, a drawer alone for each entry, gone on with: what was there is there, the new entries have headings, and it is read and offered. A fork of a new one gives the same messages.
- Opened, by **IO-126: Canonical Org transcript encoding**, Each section: STARTUP, with `org-startup-folded` t: every text in sight, System and Thinking folded, each Tool call and Approval a heading over one folded line.
- Of 942 tests, 52 fail with it for the form; those looked at hold it as text. `views-show-each-line-of-a-content` is one: it empties an answer by replacing text in the file. 17 more failed for what the copy lacked, such as extensions-guide.md.

| | Write | Read |
|---|---|---|
| a line of 2 MB | 0.04 s | 0.05 s |
| 20,000 `src_` in a row, with "[" after the last | 0.03 s | 0.03 s |
| 20,000 `src_a[` in a row | 0.05 s | 0.08 s |
| 1 MB of prose | 0.05 s | 0.06 s |
| 0.9 MB, a star and `src_elisp[x]{y}` in every line | 0.37 s | 0.31 s |
| a drawer's field with 100,000 `SRC_` | 0.47 s | 0.45 s |

## Steps

1. The citations first, a commit of their own: IO-137 to IO-138, IO-23 to IO-140, IO-61 to IO-141, in every `.el` file. Then `grep` finds none of the three. Those of a rule that is gone go with its code.

2. The text, written and read. (**IO-138: Canonical transcript message encoding**, Format and Each field: text.)
   - Written: `#+begin_example`, the text by `emacs-as-harness--unicode`, `org-escape-code-in-string`, and the comma after each `src`, a line break, `#+end_example`. Null writes no block, an empty text an empty line in one.
   - The comma after `src`: from each `[` and `{`, back over the characters a name can hold, and there each `src`, its commas, and `_` with one character or more between it and the bracket. So each run is searched once. `case-fold-search` is t. Reading takes one comma away at the same places, then Org's.
   - Read: where the line is `#+begin_example`, up to the first line that is `#+end_example` and nothing else; a text's own has its comma. No block is null. A block without an end is out of form, at its first line. What follows the block has to be a heading or the end of the section, as now. (**UI-79: The reply where a transcript cannot be read**, the line.)

3. The entries of Tool calls and Approvals, each with its heading. (**IO-140: Canonical transcript Tool call encoding** and **IO-141: Canonical transcript Approval encoding**, Format.)
   - One function writes an entry, for a Tool message, an Approval, and a fork. The name is that of the message's type, read from the message, or of the answer. The drawer of Branches keeps none. (**IO-27: Canonical transcript fork encoding**, Format.)
   - The reader takes an entry with or without a heading in these two sections: one of the four names in the one, of the two in the other, and goes by the message and the answer, not by the name. It uses `emacs-as-harness--read-own-drawer`, as messages do. Another heading there is out of form.
   - `emacs-as-harness--goto-section-end` stays: it looks for `* ` at a line's start, which neither `** ` nor a text gives.

4. In every drawer, `src_` in any letter case is written with `\u005f` for its `_`, the letters as they are, and read back so. (**IO-138**, the paragraph on the writer.)

5. The tests that hold the form of task 2 are changed through the functions that make a message's text. `emacs-as-harness-append-message-keeps-org-from-a-formula-and-a-header` and `emacs-as-harness-org-runs-nothing-in-a-written-text` go, for the first two below. In `start-test--texts` the rows with a formula, with none, and of 300,000 characters go.

6. Write these tests, and no more, each seen failing first:
   - The examples of **IO-138**, **IO-140**, and **IO-141**, word for word: those written, by the writer; those refused, by the reader.
   - Org runs nothing: a table in place of `emacs-as-harness-org-runs-nothing-in-a-written-drawer`, in one separate Emacs with a throwaway HOME. The pieces: a formula, `src_` with a header, `SRC_` with a name whose -mode is counted, a call that names a file, one with a remote name whose handler is counted, a macro that makes up `src_`, a diary line, a remote picture. The places: a text, the thinking, `buffers`, a Tool call that is not the first, an Approval that is not the first. The ways: opening with `font-lock-ensure`, TAB, C-c C-c, ASCII, HTML, `org-icalendar-export-to-ics`, `org-babel-execute-buffer`, `org-link-preview`. Each piece is seen to be taken by at least one way where it stands bare in a text. The program in the knowledge base's text does most of it.
   - `start-test--texts` gets: `#+end_example` alone, with a comma, with spaces before it, and in capitals; `src` in both letter cases with `[`, `{`, commas, and a second `src_` in the name; and what is measured above, 2 MB in a line, 20,000 `src_` in a row, 1 MB. A few hundred made-up texts, from a fixed seed, go the same way. No time is checked, but by the test's own end.
   - The oldest form, with a Tool call and an Approval without headings, and `src_` as it is in a drawer, gets a message, a Tool call, and an Approval: what was there is there byte for byte, and all of it is read. The test of an old transcript that gets a message is extended for it.
   - A heading of another name in Tool calls, and a block without its end: out of form, at that line.

7. The knowledge base: the text beside this plan, `plan-14/knowledge.org` in the scratchpad, goes into `docs/knowledge-base/emacs-org-element.org` as its last part. Its table takes the place of the program in `t27/5-call.diff`; of that, the two facts on a call with a file are kept there. In "Org runs a formula and a header in a text", the sentence on `call_` ends "where the user's Library of Babel has the name, and where the name gives a file: see the last part".

8. Run `elk test`, `elk test-4x`, and once `test/provider-end-to-end-test.el` with the real model.

9. Try it with keys, in a throwaway Emacs with a throwaway HOME: ask for a table and for a change that needs an Approval, open the transcript, TAB in the table, C-c C-e h H; resume it, fork it, open the fork.

## Known, and left

- C-c C-o follows a link where the user presses it: with point in a drawer, the link there, and elsewhere in an entry, one its drawer has. One to Lisp asks first; one to a remote file connects.
- Old entries stay as they are (**IO-138**, **IO-140**, and **IO-141**), and Org can run what is in them.
- A transcript in the form of task 2 cannot be read, and is refused at its first message. (**UI-79**.)
- HTML and the other exports show a Tool call and an Approval as a heading alone, since Org leaves property drawers out.
- Not run: an export to ODT, a preview of LaTeX, a graphical frame, a resume with keys, the real model.
- The agenda, built over a transcript (C-c a < a, or a transcript in `org-agenda-files`), evaluates `%%(…)` at a line's start in a text, and `<%%(…)>` in a drawer, without asking. The record keeper decided to leave that.
- `src_NAME{` in the Project's path or in the provider's name, at the file's head, has no guard. Both names are the user's own.
