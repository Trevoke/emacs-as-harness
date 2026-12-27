---
carried-out: 0778db5
---

The code, the tests, and QA.org cite the records of TRF-95 in place of those they supersede. It was tried on a copy of ce5b1a4: there are some 1240 citations in 15 files of Emacs Lisp. Each new record has its predecessor's title, and each case, example, step, and extension cited keeps its number.

## Steps

1. By a script, over the `*.el` at the root and in `test/`, and over the `:RECORDS:` lines of QA.org alone, with a word boundary on both sides:

   | From   | To     | From   | To     |
   |--------|--------|--------|--------|
   | UC-100 | UC-101 | IO-45  | IO-115 |
   | BR-56  | BR-88  | IO-65  | IO-116 |
   | BR-57  | BR-89  | IO-109 | IO-119 |
   | BR-58  | BR-90  | IO-110 | IO-118 |
   | UI-145 | UI-154 | IO-111 | IO-114 |
   | UI-147 | UI-153 | IO-112 | IO-117 |
   | SG-1   | SG-2   | DD-17  | DD-27  |

   All in one pass, so that nothing is moved twice.

2. By hand, the quotations that are no longer in the record. Everything else quoted in a citation still is; a script compared them.
   - "Four kinds of line do not fold", in `emacs-as-harness-views.el` twice and in its tests once, is "Three kinds of line do not fold". (**UI-153: The view of one Conversation**.)
   - "one that has point or selected text in it as the answer comes, with those that would fold with it, until TAB closes them", twice, is now "one that has point or selected text in it, or is thinking the user opened, as the answer comes, with those that would fold with it, until TAB closes them". The code does the first part; the thinking comes with user story 2.

3. By hand, `docs/knowledge-base/emacs-http-clients.org`, "A request over a connection of its own": the message "also has reasoning_content, which IO-111 does not name" becomes "also has reasoning_content, the model's thinking (IO-114)".

4. Left as they are: `docs/trf/`, `docs/proposals/`, `site/`, and `site-src/`. Plans keep the citations they were written with, and the lesson is made anew at the end of user story 2. README.md, extensions-guide.md, AGENTS.md, and `docs/vision.org` name none of these records.

5. Search for the 14 old identifiers in what steps 1 to 3 cover: nothing is left. The diff of the Emacs Lisp files changes comments alone. Run `elk test`.
