---
reviewed: false
---

# Tasks

What was looked at first, as ADR-15 asks: ETAF, in the knowledge base, etaf.org, from "A view of messages follows its newest text, and stays where the user scrolled" on. Its scrolling Host follows the newest text by itself, and a view can be mounted and read in batch Emacs, so the tests run as the others do.

The versions the views are built on are those tried: etaf 0.3.27, etaf-ui 0.3.22, ebox 3.1.20, and ecss 0.1.5, of revision bbcfcb0.

## Task 1: Say what a view shows

From a Conversation's messages and how it stands, the harness gives what its view shows after the status, in order: each user and assistant message under its role, a line for each Tool request, and the reply where there is no answer or the transcript cannot be written. It is text, without ETAF.

Records:
- UI-22: The view of one Conversation, all but the status, the field, and its two cases
- UI-54: The reply where the model provider gives no answer, all but its reasons
- UI-43: The reply where a transcript cannot be written
- ADR-6: Show Conversations with ETAF, apart from the core, Consequences

## Task 1a: Move the citations of the superseded records

Every citation in the code and the tests of a record that TRF-45 superseded goes to its successor, and nothing else changes. Its plan is epic-2-story-1-task-1a.md, which lists the records.

## Task 2: Let an Extension read a Conversation

Two documented functions serve an Extension: one lists the session_ids of the open Conversations, and one gives, for a session_id, what a view needs: the Project's root, the status, the transcript's path, and what task 1 gives. The views use them, and nothing else of the core's inside. The task begins with a correction to task 1: an assistant message that requested Tools and has empty content is shown without its role.

Its plan is epic-2-story-1-task-2.md. The functions of IO-56 that send and stop come with user stories 2 and 4.

Records:
- ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
- ADR-16: Build the harness's own features as Extensions
- DD-20: Conversation status
- UI-57: The view of one Conversation, its words and first example
- IO-56: What an Extension can do with a Conversation, list and read
- IO-57: The events an Extension can follow, Each field: session-id

## Task 3: Open the view as a Conversation starts, and keep it up to date

A file of its own for the views, which needs ETAF. It follows the harness's events: at started it opens the view, and at each later one it brings the view up to date. Where ETAF is not installed, or the view cannot be mounted, the Conversation goes on and the notices are given. Its tests find ETAF in ../emacs-taf, as the others find e-unit in ../e-unit.el, and say that they are skipped where it is not there.

Records:
- UC-56: Inspect a project read-only, Main success scenario step 2, the view
- UC-55: Get the model's answer in a Conversation, Main success scenario step 4, the view, and Extensions 1a, 1c, 3b, 3c, 3d, and 4b, what the view shows
- BR-50: A Conversation goes on only once its transcript is whole, what the view shows
- UI-22: The view of one Conversation, the status, and how the view follows the newest text
- ADR-6: Show Conversations with ETAF, apart from the core

## Task 4: Give no notice in the Conversation's own view

A view's Buffer says whose it is in a documented variable, which the core reads and any other view could set. The notice is left out where the selected window shows the Conversation's view.

Records:
- UI-45: The notice that a Conversation has its answer, or gets none, the clause on the selected window
- ADR-6: Show Conversations with ETAF, apart from the core, Consequences

## Known gaps until later work

- Until user story 2, the view has no field, and no further message can be sent.
- Until user story 3, a view the user closed cannot be opened again; the notice names the transcript.
- Until question 4 of epic-2.md is answered, the view goes on saying running while the harness asks the user a question.
