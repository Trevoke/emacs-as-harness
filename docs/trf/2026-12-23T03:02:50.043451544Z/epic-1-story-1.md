---
reviewed: false
---

# Tasks

Task 1, naming the Project in the canonical Org transcript, is planned in the folder 2026-12-23T02:19:47.720350324Z, is carried out at ec059d676a62f375188fb921ae4f6b8caf429c6e, and is not repeated.

## Task 2: Send the request without waiting, and append only an answer

Every place that cites a record withdrawn since task 1 cites the one that stands in its place. Starting a Conversation returns at once, and the answer is appended when it arrives. Where the provider cannot be reached, answers with an HTTP error, gives an unreadable answer, or gives none within the time limit, no assistant message is appended. A reply after the time limit is dropped, nothing of a request is left once it ends, and no redirect is followed. The synchronous request is removed, with the test that stands in for it.

Records:
- UC-39: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, Extension 1a, and Variation var 1
- UC-40: Inspect a project read-only, Main success scenario steps 1 and 2, in citations
- BR-17: User source state changes only by a change the user approved, Rule
- BR-35: Nothing goes to another machine without the user's agreement, Rule, for redirects and proxies
- UI-29: The reply where the model provider gives no answer, the reasons of cases 1 to 4
- UI-31: The command that starts a Conversation, in a citation
- IO-22: OpenAI-style raw API interaction messages, Format and Each field but for tools and tool_calls
- IO-26: Canonical transcript message encoding, Each field: role and content
- DD-17: Provider time limit defcustom
- ADR-5: Send provider requests asynchronously

## Task 3: Keep each Conversation's status, and tell of its events

The harness holds the status of every Conversation of the running Emacs, with the reason where no answer came, and runs emacs-as-harness-event-functions when a Conversation has started and has its first message, the user sends a message, the model answers, and no answer comes.

Records:
- UC-39: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- UI-29: The reply where the model provider gives no answer, the reasons of cases 1 to 4
- IO-39: The events an Extension can follow, types started, message, answered, and failed
- DD-16: Conversation status, waiting, running, and failed
- ADR-8: Extend the harness with ordinary Emacs Lisp

## Task 4: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, or the directory is in no Project, the harness gives the reply that says so and creates no transcript. Where the user cancels or gives an empty message, it deletes the transcript, and the Conversation is not among those it holds.

Records:
- UC-40: Inspect a project read-only, Main success scenario steps 1–3, and Extensions 1a, 1c, and 2a
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-33: The reply where no model is set
- UI-34: The reply where there is no Project
- UL-4: Project
