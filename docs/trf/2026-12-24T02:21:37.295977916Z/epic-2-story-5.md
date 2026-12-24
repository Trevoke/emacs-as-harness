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

## Later tasks

- Task 2: The command that resumes: whom it offers, in which order and words, its replies, and the model provider; the Conversation is then open, waiting or failed, and the event resumed is told. (UC-63, steps 1 and 2 and all extensions; UI-59, UI-78, UI-79, UI-64, BR-60, IO-65.)
- Task 3: The view opens at that event, and with the next message each Tool call that Emacs ended gets its error. (UC-63, step 2; UI-80; BR-54, Example 3; UC-59, Extension 1d.)

## Known gaps until later work

- The reading passes over the section Approvals: what a view shows of a change, and its undoing, end with the Emacs it was made in (UI-80, case 3; IO-64, Each field: tool-call-id). Until epic 3 no transcript has Snapshots or branches; the reading passes over them too.
- A transcript resumed in two running Emacsen is written by both, and neither knows of what the other wrote (epic-2.md, "Rare cases, for later").
