---
reviewed: fff15f6
---

# User stories

This epic is TRF-99 (`docs/proposals/TRF-99.txt`), with what TRF-103, TRF-104, and TRF-105 changed of it. An outline: epic-8-story-1-task-1.md, epic-8-story-2-task-1.md, epic-8-story-2-task-2.md, epic-8-story-2-task-3.md, epic-8-story-2-task-4.md, and epic-8-story-3-task-1.md are planned; story 3, task 2 gets its plan once the one before is carried out. After each the harness is whole.

It stays in this folder, as epics 6 and 7 did: the code follows the same version of the records, brought forward by one proposal, and the inferences are in one file.

The order is the one that was asked for, with epic 9 between stories 1 and 2. Resuming rests on nothing else. The transcript comes before the names of the Buffers, since those are kept in the drawer that the new form brings; the other way round they would be written in the old form first.

Sizes: S changes words or one place, M a few functions and their tests, L would be split.

## User story 1: Resume a Conversation from anywhere

UC-103: Resume a conversation; UI-158: The command that resumes a Conversation; UI-159: The words that ask which Conversation to resume; UI-160: The reply where there is no Project.

1. The question offers the Conversations of every Project, this one's first. M, with a first commit that moves the citations whose words did not change, S. epic-8-story-1-task-1.md.

## User story 2: Read a transcript as an Org file

IO-126: Canonical Org transcript encoding; IO-138: Canonical transcript message encoding; IO-140: Canonical transcript Tool call encoding; IO-141: Canonical transcript Approval encoding.

1. The harness reads both forms, and writes the old one still: a heading with its drawer, its text with the commas taken away, and the thinking under it. The places that search a transcript without reading it whole learn the new form too, the one that offers it to resume first: its search for `:role: user` over `:content:` could be met by the text of a message. M.
2. The harness writes the new form: each message, a fork's copy of them all, STARTUP, and the page break; into an old transcript with the next message, which leaves what is there. M.
3. A transcript opened in Org by the user: headings, folding, no file-local variables taken from a message, and what a transcript with both forms looks like. A trial, and what it finds. S. Tried as story 3, task 1 was planned; what it left to build, TRF-103 settled, and was built with task 2; TRF-105 settles it another way: each text in an example block, a heading for each Tool call and Approval. M. epic-8-story-2-task-3.md, built after story 3, task 1.
4. The first line that has Emacs read a transcript as UTF-8, whatever a message holds (IO-143, by TRF-107). S. epic-8-story-2-task-4.md; it mends what is published.

What the first trial of task 3 found, with task 2's writer, GNU Emacs 31.1, Org 9.8.7, in a graphical frame and with `emacs -Q --batch`, `org-startup-folded` set to t:

- A new transcript opens with every message in sight. System and Thinking are folded to their headings, and every drawer to one line. S-TAB folds it to its four sections. In one with both forms, the old messages are a folded drawer each, and the new ones read as in a new transcript.
- No file-local variable was taken from a message, with all of them allowed. A transcript of 2,000 messages, 2.7 MB, opened in 0.9 s.
- A block of code and a formula line below a table, both with "#+", have their comma and are nothing to Org: C-c C-c on them says that it can do nothing there. Links that run Lisp or a shell ask first.
- **A table runs Lisp.** A cell of a message that begins with "=" or ":=" is a formula to Org. TAB, RET, or C-c C-c with point in it ran the Emacs Lisp it held, wrote a file, and asked nothing. A model can write such a cell, and TAB is how one moves through a table. **IO-131: The file an Artifact is saved in**, Each section: table, guards against this; IO-127 did not for a message.
- C-c C-c on a piece of code within a line, `src_emacs-lisp[:var x=(…)]{…}`, asks, but runs what is after `:var` before it asks.

Both are guarded against since TRF-103 by commas of the harness's own, and since TRF-105 by the example block: **IO-138: Canonical transcript message encoding**, Each field: text.

All three go into the copies in use together: with the first alone, a message in the old form could go after one in the new, and would be read as its text.

## User story 3: The model knows which Buffers are open

BR-93: The model is told the names of the open Buffers with each message; BR-94: list_buffers names Emacs buffers and refuses undeclared operations; UC-105: Get the model's answer in a Conversation, Main success scenario step 1; IO-136: OpenAI-style raw API interaction messages, Each field: content and buffers; UI-165: The question before a provider on another machine is used.

1. The line that names the Buffers is made as a message is sent, kept with it, and sent with it from then on; the user's text is shown without it, also to an Extension, and a fork and a resume keep it. list_buffers goes by the same Buffers, and the question before another machine is used says that their names are told. M. epic-8-story-3-task-1.md.
2. The words elsewhere, for the whole epic: QA.org with the user's two notes on resuming and on the transcript and its `:RECORDS:` lines, but for those of story 3, task 1, which changes them itself, and the sentence on transcripts in `site/index.html`. S.

## Where each citation moves

| Record | Successor | In |
|---|---|---|
| UC-101 | UC-102, UC-105 | all but those of step 1, to UC-102: story 1, first commit. Those of step 1, to UC-105, 24 with QA.org's: story 3, task 1 |
| UC-102 | UC-105 | all, 180 lines: story 3, task 1, first commit; only step 1 has other words |
| UC-95 | UC-103 | all but those of step 1 and Extensions 1a and 1d: story 1, first commit. The other 7: with the work of story 1 |
| UI-59, UI-111 | UI-158, UI-159 | with the work of story 1 |
| UI-65 | UI-160 | where a Conversation is started: story 1, first commit. Where one is resumed: with the work of story 1 |
| IO-102 | IO-126 | the sections PROJECT, PROVIDER, messages, and tool-calls by themselves: story 1, first commit. Those that name Format, all sections, or an example, 14 of them: story 2, tasks 1 and 2 |
| IO-126 | IO-143 | all, 47: story 2, task 4, first commit; coding, Format, and the examples have other words |
| IO-121 | IO-127, IO-135 | all 64 with story 2, tasks 1 and 2: the form is another in every part |
| IO-135 | IO-137 | all, some 100: story 3, task 1, first commit; only buffers has other words |
| IO-137 | IO-138 | all, some 110: story 2, task 3, first commit; Format, text, and the fields of a drawer have other words |
| IO-23 | IO-140 | all, 40: story 2, task 3, first commit |
| IO-61 | IO-141 | all, 27: story 2, task 3, first commit |
| IO-124 | IO-128, IO-136 | all but those that name Format, all fields, or content, to IO-128: story 1, first commit. The others, to IO-136, 34: story 3, task 1 |
| IO-128 | IO-136 | all, 51: story 3, task 1, first commit; only Format, content, and buffers have other words |
| BR-11 | BR-94 | story 3, task 1: 4 |
| UI-146 | UI-165 | story 3, task 1: 3, and one line of QA.org |
| IO-117 | IO-132 | with Artifacts, epic 10: only what an Extension does with an Artifact is new |
| IO-131 | IO-139 | with Artifacts, epic 10: no code cites it |
| UI-161 | UI-164 | with Artifacts, epic 10: only the line of an Artifact is new |

TRF-102's successors, IO-133 and IO-134, are in place since de984cf. The numbers of story 3, task 1 are counted in the code and tests with task 2's work in the tree, and grow or shrink with it; the others are of 0998efc. The `:RECORDS:` lines of QA.org move with its words, in story 3, task 2. Plans that were carried out keep their citations.
