---
carried-out: 1a6f27d
---

A transcript says in its first line that it is Org in UTF-8, so that Emacs opens it as it was written, whatever a message in it holds.

It comes next, before epic-10-story-3-task-1.md, which writes the same line in a saved Artifact: without it, a message can have Emacs call a function whose name ends in -mode as the user opens the transcript. It comes after epic-8-story-2-task-3.md, whose commas it makes hold.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**: a first line with `coding:` is Emacs's own way to say how a file is read, and `set-auto-coding` takes it before anything the file holds further down. Tried on a copy with the steps below, each transcript opened by `find-file-noselect` outside of a `load`, with LC_ALL=C and with C.UTF-8, which gave the same:

| A user's message with | without the line | with it |
|---|---|---|
| ESC ( B between "src" and "_NAME{x}" | read as iso-2022-7bit; the three characters lost; NAME-mode called | UTF-8, whole, not called |
| ESC ( I | read as iso-2022-7bit, text lost | UTF-8, whole |
| a form feed, then a list of file-local variables with "coding: latin-1" | read as Latin-1 | UTF-8 |
| the same with "coding: iso-2022-7bit", and the split src | text lost, NAME-mode called | UTF-8, not called |
| the same with "coding: utf-7" | the opening ends in "Invalid base64 data" | UTF-8, whole |
| the same with "coding: utf-16"; "unibyte: t"; accents; NUL; CR; characters that are no Unicode | not all tried | UTF-8, whole |

The harness itself reads a transcript as UTF-8 whatever it holds, so nothing it sent or resumed was ever wrong.

What counts lines from the top: `emacs-as-harness--put-provider` (two lines), `emacs-as-harness--complete-transcript` (two lines and PROVIDER), and `emacs-as-harness--read-transcript` (TITLE first). `emacs-as-harness--project-of`, `emacs-as-harness--offer`, and the search for the first message look for their line by its text, and stay as they are. A fork's transcript is made by `emacs-as-harness--write-canonical-transcript`, and so has the line.

## Steps

1. First commit, citations alone: IO-126 becomes IO-143 in emacs-as-harness.el, emacs-as-harness-fork.el, test/emacs-as-harness-test.el, test/raw-api-start-test.el, and test/emacs-as-harness-worktree-test.el. The quoted phrase "put in with the next message it writes there" stands as it was.

2. The line is one constant, and `emacs-as-harness--write-canonical-transcript` writes it first. (**IO-143: Canonical Org transcript encoding**, Format and Each section: coding.)

3. `emacs-as-harness--complete-transcript` puts it first where the Buffer begins with "#+TITLE:", and only there; its search for the place of STARTUP then counts one line more. What was there stays as it is, byte for byte. A Tool's entry or an Approval alone does not bring it, as with STARTUP. (**IO-143**, "put in with the next message it writes there"; **BR-50: A Conversation goes on only once its transcript is whole**, Rule.)

4. `emacs-as-harness--put-provider` goes to the line after the first "#+PROJECT: ", and counts no lines: it is called before the coding line is put in. (**IO-143**, Each section: PROVIDER.)

5. `emacs-as-harness--read-transcript` goes past the line where the file begins with exactly it. Nothing more is needed: where it is missing, TITLE is first and is read; a changed one is a fault at line 1, and a second one, or one after TITLE, at line 2. (**IO-143**, Format, and Examples, refused; **UC-103: Resume a conversation**, Extension 2a; **UI-79: The reply where a transcript cannot be read**, the line.)

6. Write these tests, and no more, each seen failing first:
   - A transcript opened as the user opens it: a message with ESC ( B between "src" and "_NAME{x}", NAME-mode being the test's own, and one with a form feed and a list with "coding: latin-1" and an accent. It is opened by `find-file-noselect` in an Emacs of its own with a throwaway HOME, once with LC_ALL=C and once with C.UTF-8, by a function called with `-f`: inside a `load`, `set-auto-coding-for-load` is t, and Emacs decides otherwise. The Buffer holds what the file holds, in org-mode, and NAME-mode was not called.
   - In the test of an old transcript kept byte for byte: the line is there once after two messages, with a provider, without one, and with a provider that is put in and changed.
   - In the table of transcripts out of their form: the line with latin-1, line 1; twice, line 2; after TITLE, line 2. And one with the line, and one without, are read.
   - A fork of a transcript without the line has it once.
   The tests that compare a whole new transcript, or its head, get the line; `emacs-as-harness-test--transcript` has it in one place for many.

7. Knowledge base, docs/knowledge-base/emacs-org-element.org, after "What Org runs, by where it stands", with the table above:

   ```
   ** A file's text can choose the encoding Emacs reads it in
   Source: local runs on 2026-12-28, GNU Emacs 31.1 with Org 9.8.7, LC_ALL=C and C.UTF-8 alike, each file opened by `find-file-noselect` in a function called with -f.

   - A file of ASCII alone with ESC ( B in it is read as iso-2022-7bit, and the three characters are gone from the Buffer. What stood on either side of them stands together then: "src", ESC ( B, "_NAME{x}" has no comma, since the writer saw no "src_", and Org calls NAME-mode as it colours it.
   - A list of file-local variables in the last 3,000 characters sets the encoding by its "coding:", where it stands after the first line of them that begins with a form feed (`find-auto-coding` in mule.el). A form feed in a message is such a one, though the file ends with another; the search for the other variables goes by the last.
   - A list of one's own at the end of the file does not hold (tried as TRF-107 was drafted); a first line with "coding: utf-8" holds against both.
   - Within a `load`, `set-auto-coding-for-load` is t, and "unibyte: t" in such a list then has the file read as raw bytes despite the first line. A trial or a test must not open the file there.
   ```

   And in docs/knowledge-base/writing-tests.org: "A file is not opened as the user opens it while a file is being loaded: `set-auto-coding-for-load` is t then. Open it from a function called with -f."

8. QA.org, under the line on opening a transcript: "- [ ] Open the transcript of a new Conversation → its first line is "# -*- mode: org; coding: utf-8 -*-", and the rest reads as before. Send a message in an old one that you resumed → it has the line too." Add IO-143 to the RECORDS of that heading.

9. Run `elk test`, `elk test-4x`. The real model is not needed. Resume one old transcript, a copy, in a throwaway HOME, send a message, and open it.

## Known, and left

- An old transcript is without the line until its next message, and one that is never resumed stays so. Until then it can still be read in another encoding as the user opens it.
- "src_NAME{x}" in the path of a Project or the name of a provider has Org call NAME-mode: neither has a comma. Both are the user's own words, and not the model's.
- A user who changes the first line by hand cannot resume that Conversation; the reply names line 1.
- A user's own `auto-coding-alist` or `auto-coding-regexp-alist` goes before the first line.
- A program that hands the file to Emacs with an encoding of its own, such as C-x RET c, is not held.
- A transcript with "unibyte: t" in a message, read with `set-auto-coding-for-load` t, is read as raw bytes. No command opens a file so.
