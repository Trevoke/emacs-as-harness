---
reviewed: false
---

# User stories

This epic is TRF-99 (`docs/proposals/TRF-99.txt`). An outline: epic-8-story-1-task-1.md, epic-8-story-2-task-1.md, epic-8-story-2-task-2.md, and epic-8-story-3-task-1.md are planned; story 2, task 3 needs no plan as the records stand, and story 3, task 2 gets its plan once the one before is carried out. After each the harness is whole.

It stays in this folder, as epics 6 and 7 did: the code follows the same version of the records, brought forward by one proposal, and the inferences are in one file.

The order is the one that was asked for, with epic 9 between stories 1 and 2. Resuming rests on nothing else. The transcript comes before the names of the Buffers, since those are kept in the drawer that the new form brings; the other way round they would be written in the old form first.

Sizes: S changes words or one place, M a few functions and their tests, L would be split.

## User story 1: Resume a Conversation from anywhere

UC-103: Resume a conversation; UI-158: The command that resumes a Conversation; UI-159: The words that ask which Conversation to resume; UI-160: The reply where there is no Project.

1. The question offers the Conversations of every Project, this one's first. M, with a first commit that moves the citations whose words did not change, S. epic-8-story-1-task-1.md.

## User story 2: Read a transcript as an Org file

IO-126: Canonical Org transcript encoding; IO-127: Canonical transcript message encoding.

1. The harness reads both forms, and writes the old one still: a heading with its drawer, its text with the commas taken away, and the thinking under it. The places that search a transcript without reading it whole learn the new form too, the one that offers it to resume first: its search for `:role: user` over `:content:` could be met by the text of a message. M.
2. The harness writes the new form: each message, a fork's copy of them all, STARTUP, and the page break; into an old transcript with the next message, which leaves what is there. M.
3. A transcript opened in Org by the user: headings, folding, no file-local variables taken from a message, and what a transcript with both forms looks like. A trial, and what it finds. S. Tried as story 3, task 1 was planned; it leaves nothing to build as the records stand, and one question.

What the trial of task 3 found, with task 2's writer, GNU Emacs 31.1, Org 9.8.7, in a graphical frame and with `emacs -Q --batch`, `org-startup-folded` set to t:

- A new transcript opens with every message in sight. System and Thinking are folded to their headings, and every drawer to one line. S-TAB folds it to its four sections. In one with both forms, the old messages are a folded drawer each, and the new ones read as in a new transcript.
- No file-local variable was taken from a message, with all of them allowed. A transcript of 2,000 messages, 2.7 MB, opened in 0.9 s.
- A block of code and a formula line below a table, both with "#+", have their comma and are nothing to Org: C-c C-c on them says that it can do nothing there. Links that run Lisp or a shell ask first.
- **A table runs Lisp.** A cell of a message that begins with "=" or ":=" is a formula to Org. TAB, RET, or C-c C-c with point in it ran the Emacs Lisp it held, wrote a file, and asked nothing. A model can write such a cell, and TAB is how one moves through a table. **IO-131: The file an Artifact is saved in**, Each section: table, guards against this; **IO-127**, Each field: text, does not.
- C-c C-c on a piece of code within a line, `src_emacs-lisp[:var x=(…)]{…}`, asks, but runs what is after `:var` before it asks.

Question: should a transcript guard against the table? Recommended: yes, and before task 2's writer goes into use, so that no transcript is written without it. It needs a change to **IO-127**, Each field: text: a line that begins with "|", after nothing but spaces, tabs, and commas, and has a cell that begins with "=" or ":=", gets one comma more too, which reading takes away. Org then takes that row for plain text; other tables stay tables. A prototype gave 200,000 made-up texts back as they were, and wrote 50,000 without a "|" as Org's own function does. Once it is accepted it is task 3, S: the writer, the reader, and two rows in the table of texts. The code within a line is left: C-c C-c on code asks for it to be run.

For the knowledge base, `docs/knowledge-base/emacs-org-element.org`, added with story 3, task 1:

- "A cell of a table that begins with = is run": "`org-table-maybe-eval-formula` takes a cell that begins with = or := for a formula. TAB, RET, and C-c C-c in a cell with `:='(write-region "x" nil "f")` wrote the file and asked nothing; so did TAB from the cell before, then TAB. A comma before the row, or a zero width space before the =, kept Org from it. `org-table-formula-evaluate-inline`, set to nil, turns it off; Emacs does not take it for safe as a file-local variable."
- "Inline code runs its :var before Org asks": "C-c C-c on `src_emacs-lisp[:var x=(write-region "x" nil "f")]{x}`, the question answered with no: the file was written."

The first two go into the copies in use together: with the first alone, a message in the old form could go after one in the new, and would be read as its text.

## User story 3: The model knows which Buffers are open

BR-91: The model is told the names of the Project's Buffers with each message; UC-102: Get the model's answer in a Conversation, Main success scenario step 1; IO-128: OpenAI-style raw API interaction messages, Each field: content and buffers.

1. The line that names the Buffers is made as a message is sent, kept with it, and sent with it from then on; the user's text is shown without it, also to an Extension, and a fork and a resume keep it. M.
2. The words elsewhere, for the whole epic: QA.org with the user's two notes on resuming and on the transcript and its `:RECORDS:` lines, and the sentence on transcripts in `site/index.html`. S.

## Where each citation moves

| Record | Successor | In |
|---|---|---|
| UC-101 | UC-102 | all but those of step 1: story 1, first commit. Those of step 1, 23 of them: story 3, task 1 |
| UC-95 | UC-103 | all but those of step 1 and Extensions 1a and 1d: story 1, first commit. The other 7: with the work of story 1 |
| UI-59, UI-111 | UI-158, UI-159 | with the work of story 1 |
| UI-65 | UI-160 | where a Conversation is started: story 1, first commit. Where one is resumed: with the work of story 1 |
| IO-102 | IO-126 | the sections PROJECT, PROVIDER, messages, and tool-calls by themselves: story 1, first commit. Those that name Format, all sections, or an example, 14 of them: story 2, tasks 1 and 2 |
| IO-121 | IO-127 | all 64 with story 2, tasks 1 and 2: the form is another in every part |
| IO-124 | IO-128 | all but those that name Format, all fields, or content: story 1, first commit. The others, some 40: story 3, task 1 |
| IO-117 | IO-132 | with Artifacts, epic 10: only what an Extension does with an Artifact is new |
| UI-161 | UI-164 | with Artifacts, epic 10: only the line of an Artifact is new |

TRF-102's successors, IO-133 and IO-134, are in place since de984cf. What is left of UC-101 is 24 lines, of IO-124 34, counted with task 2's work in the tree. The other numbers are of 0998efc. The `:RECORDS:` lines of QA.org move with its words, in story 3, task 2. Plans that were carried out keep their citations.
