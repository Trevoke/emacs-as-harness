---
reviewed: false
---

# Tasks

The user chooses among the Conversations of the Project whose transcripts are in the Session storage root. The harness reads the transcript back, lists the Conversation, and opens its view; it waits for the user, or is failed where its last message has no answer. One that cannot be read is offered as unreadable, and choosing it says where the fault is. Tool calls Emacs ended before get their error with the next message.

What was looked at first, as ADR-15 asks: org-element, Org's own parser, in the knowledge base, emacs-org-element.org.

## Task 1: Read a transcript back

From a transcript the core gets the Conversation's Project and its messages, with what each Tool gave, as they were before Emacs ended, or the line at fault. Nothing shows it to the user yet. Its plan is epic-2-story-5-task-1.md.

Records:
- UC-63: Resume a conversation, Main success scenario step 2, the reading, and Extension 2a
- IO-16: Canonical Org transcript encoding, all but approvals and branches
- IO-45: Canonical transcript message encoding, all but snapshot
- IO-23: Canonical transcript Tool call encoding
- IO-22: OpenAI-style raw API interaction messages, Each field: tool_calls and tool_call_id
- UI-79: The reply where a transcript cannot be read, the line
- ADR-15: Use what Emacs and its packages have before writing our own, Decision

## Task 2: The command that resumes

The user chooses among the Conversations of the Project; the one chosen is open, waiting or failed, and the event resumed is told. An Extension can use it, and the list shows it, but no view opens yet. Its plan is epic-2-story-5-task-2.md.

Records:
- UC-63: Resume a conversation, but for the view step 2 opens
- UI-59: The command that resumes a Conversation
- UI-78: The words that ask which Conversation to resume
- UI-79: The reply where a transcript cannot be read
- UI-60: The words that ask which model provider to use
- UI-61: The reply where no model is set, case 1
- UI-62: The reply where the list of providers has a bad entry
- UI-64: The reply where the model provider gives no answer, a Conversation resumed as failed
- UI-65: The reply where there is no Project
- BR-60: The default provider answers unless the user chooses another, Example 5
- DD-20: Conversation status, waiting and failed
- IO-65: The events an Extension can follow, type resumed

## Task 3: The view opens, and interrupted Tool calls get their error

The user can try the story once this is done. Its plan is epic-2-story-5-task-3.md.

Records:
- UC-63: Resume a conversation, Main success scenario step 2, the view
- UI-80: The view of one Conversation
- BR-54: Every Tool call has an answer before the model is sent more, Example 3
- UC-59: Get the model's answer in a Conversation, Extension 1d

No later task is foreseen.

## A question for the record keeper

**May a transcript with a fault further down be offered by its first message?** UI-78: The words that ask which Conversation to resume, gives one that is out of its form as "unreadable", so each transcript of the Project is read whole before the question can stand. Example: a Project with 200 Conversations of 180 KB each; the question comes after 3.4 seconds, and after 0.05 where each is read only up to its first message. Recommended: yes: "unreadable" only where the Project or the first message cannot be read; for any other fault the user reads the line once they choose it, as UI-79: The reply where a transcript cannot be read, has it. Needs a successor of UI-78. Task 2 is planned by UI-78 as it stands; where the record keeper agrees, step 2 of its plan reads each transcript only up to its first message, by a search and without Org's parser, and its first test gets a transcript with a fault further down, offered by its first message.

## Known gaps until later work

- The reading passes over the section Approvals: what a view shows of a change, and its undoing, end with the Emacs it was made in (UI-80, case 3; IO-64, Each field: tool-call-id). Until epic 3 no transcript has Snapshots or branches; the reading passes over them too.
- A transcript resumed in two running Emacsen is written by both, and neither knows of what the other wrote (epic-2.md, "Rare cases, for later").
- A Project that was moved, or whose directory is gone, has none of its Conversations offered (epic-2.md, "Rare cases, for later").
