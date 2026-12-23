---
reviewed: false
---

# Tasks

## Task 1: Name the Project in the canonical Org transcript, and cite only standing records

The transcript names the root of the Project, written as an absolute path. Every place in emacs-as-harness.el and test/ that cites a withdrawn record cites the one that stands in its place. The test of the customization group and the fallback to a directory in no repository are removed, since no standing record gives either.

Records:
- UC-27: Inspect a project read-only, Main success scenario steps 1 and 2
- BR-17: User source state changes only by a change the user approved
- IO-15: Conversation export and provider-session references
- IO-16: Canonical Org transcript encoding
- UL-11: User source state

## Task 2: Send the request without waiting, and append only an answer

Starting a Conversation returns at once. The answer is appended when it arrives. Where the provider cannot be reached, answers with an HTTP error, or gives an unreadable answer, no assistant message is appended and the reason is kept for the view of epic 2. The synchronous request is removed, with the test raw-api-request-without-response-buffer-keeps-current-buffer, which stands in for a call the harness no longer makes; a test that a request without an answer leaves the user's buffers alone takes its place. The test raw-api-request, and the tests that start a Conversation, wait for the answer instead of having it returned.

Records:
- UC-29: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, Extension 1a, and Variation var 1
- BR-17: User source state changes only by a change the user approved, Rule
- IO-22: OpenAI-style raw API interaction messages, Format and Each field but for tools, tool_calls, and key
- IO-26: Canonical transcript message encoding, Each field: role and content
- ADR-5: Send provider requests asynchronously

## Task 3: Keep each Conversation's status, and tell of its events

The harness holds the status of every Conversation of the running Emacs, and runs emacs-as-harness-event-functions when a Conversation starts, the user sends a message, the model answers, and no answer comes.

Records:
- UC-29: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- IO-24: The events an Extension can follow, types started, message, answered, and failed
- DD-16: Conversation status, waiting, running, and failed
- ADR-8: Extend the harness with ordinary Emacs Lisp

## Task 4: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, the harness gives the reply that says so and creates no transcript.

Records:
- UC-27: Inspect a project read-only, Main success scenario steps 1–3, and Extension 1a
- UI-2: The command that starts a Conversation
- UI-3: The reply where no model is set
