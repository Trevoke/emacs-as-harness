---
reviewed: false
---

# Tasks

Task 1, naming the Project in the canonical Org transcript, is planned in the folder 2026-12-23T02:19:47.720350324Z and carried out at ec059d676a62f375188fb921ae4f6b8caf429c6e. Task 2, sending the request without waiting, is planned in the folder 2026-12-23T03:02:50.043451544Z and was done at cdf1d34; task 3 repaired it. None is repeated.

Task 3, sending the request with the harness's own HTTP client, is planned in the folder 2026-12-23T04:02:27.108665881Z and was carried out at 037cb8b. Its review found that a question of Emacs's about the provider's connection was put again each second and nothing was ever sent; that an unknown host was not told within a time limit of 1 second; that a port above 65535 reached another port; and that some tests did not cite, or asserted more than, what the records give. Task 4 settles these, with what BR-41: Getting an answer asks the user only the harness's own questions, and IO-45: Canonical transcript message encoding, have since given.

## Task 4: Ask the user nothing of Emacs's while an answer is awaited

Every place that cites a record withdrawn since task 3 cites the one that stands in its place. Where Emacs would ask about the provider's connection, nothing is sent, the user is asked nothing, and the reason is that the certificate is untrusted or the connection insecure; what the user has accepted in Emacs is not refused. A connection that is only slow is left alone. The transcript is UTF-8, and appending to it asks nothing where the user has it open. An unknown host is told within any time limit, and an endpoint whose port is none has no address.

Records:
- UC-46: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- BR-41: Getting an answer asks the user only the harness's own questions
- UI-42: The reply where the model provider gives no answer, the reasons of cases 1, 4, 7, and 8
- BR-39: Nothing goes to another machine without the user's agreement, in citations
- IO-22: OpenAI-style raw API interaction messages, Each field: endpoint
- IO-45: Canonical transcript message encoding, Format
- DD-17: Provider time limit defcustom
- ADR-14: Send provider requests with an HTTP client of the harness's own

## Task 5: Keep each Conversation's status, and tell of its events

The harness holds the status of every Conversation of the running Emacs, with the reason where no answer came, and runs emacs-as-harness-event-functions when a Conversation has started and has its first message, the user sends a message, the model answers, and no answer comes.

Records:
- UC-46: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- UI-42: The reply where the model provider gives no answer, the reasons of cases 1 to 4, 7, and 8
- IO-39: The events an Extension can follow, types started, message, answered, and failed
- DD-16: Conversation status, waiting, running, and failed
- ADR-8: Extend the harness with ordinary Emacs Lisp

## Task 6: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, or the directory is in no Project, the harness gives the reply that says so and creates no transcript. Where the user is in no Project, that reply comes first. Where the user cancels, or gives an empty message or one of nothing but spaces and line breaks, it deletes the transcript, and the Conversation is not among those it holds.

Records:
- UC-42: Inspect a project read-only, Main success scenario steps 1–3, and Extensions 1a, 1c, and 2a
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-36: The words that ask the user for a Conversation's first message
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- UL-4: Project
