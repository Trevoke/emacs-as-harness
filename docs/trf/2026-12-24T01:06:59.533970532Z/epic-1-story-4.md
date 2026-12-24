---
reviewed: 8c0f32dc4cfd4cc8bc47178f0b4baddf48633cf9
---

# Tasks

Tasks 1 to 4 are carried out and reviewed: the plans of the first two are in the folder 2026-12-23T20:56:31.471375944Z, those of tasks 3 and 4 in the folder 2026-12-23T22:27:47.156442068Z, with the user story's known gaps and rare cases. The review owed is of task 5 alone.

## Task 5: Keep the minibuffer from the model

read_buffer gives an error in place of a minibuffer's text, whether a question is open in it or not. Emacs's `minibufferp` tells which Buffers are minibuffers. Every citation of BR-55 and IO-52 in the code and the tests moves to its successor.

Records:
- BR-57: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Example 5
- IO-54: Arguments and results of the inspection Tools, Each field: content
- UC-55: Get the model's answer in a Conversation, Main success scenario step 2
- ADR-15: Use what Emacs and its packages have before writing our own

## Review

Task 5 alone was owed a review. It is one more condition in the check of which Buffers are refused, so the record keeper's foreman read it and ran every test, the real server's included; the epic's reification review reads it afresh.
