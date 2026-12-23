---
reviewed: false
---

# Tasks

Task 1, naming the Project in the canonical Org transcript, is planned in the folder 2026-12-23T02:19:47.720350324Z and carried out at ec059d676a62f375188fb921ae4f6b8caf429c6e. Task 2, sending the request without waiting, is planned in the folder 2026-12-23T03:02:50.043451544Z and was done at cdf1d34; task 3 repaired it. None is repeated.

Task 3, sending the request with the harness's own HTTP client, is planned in the folder 2026-12-23T04:02:27.108665881Z and was carried out at 037cb8b; task 4 settled its review.

Task 4, asking the user nothing of Emacs's while an answer is awaited, is planned in the folder 2026-12-23T13:30:52.390291106Z and was carried out at 0080b51. Its review found that a certificate the user had not accepted was used where they had accepted another with the same faults; that unloading the harness broke every package's encrypted connections; that a check of Emacs's that failed was begun again each second; and that a transcript with CRLF line endings lost the answer. Task 5 settles these, with what BR-42: What the user settled in Emacs about secure connections holds for the harness, and UI-44: The reply where the model provider gives no answer, case 8, have since given.

## Task 5: Use only the connection the user has settled in Emacs

Every place that cites a record withdrawn since task 4 cites the one that stands in its place. A certificate Emacs does not trust is used only where the user accepted that very certificate. Where Emacs cannot finish checking a connection, nothing is sent, and the reason is that the connection is insecure. Once the harness is unloaded, Emacs checks connections as it did before. An answer is appended to a transcript saved with CRLF line endings, and AGENTS.md is sent as it reads.

Records:
- UC-48: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- BR-42: What the user settled in Emacs about secure connections holds for the harness
- BR-43: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 1 to 3
- UI-44: The reply where the model provider gives no answer, the reasons of cases 1, 7, and 8
- IO-16: Canonical Org transcript encoding, Each section: messages and tool-calls
- IO-22: OpenAI-style raw API interaction messages, Format and Each field: content
- DD-17: Provider time limit defcustom, in citations
- ADR-14: Send provider requests with an HTTP client of the harness's own

## Task 6: Keep each Conversation's status, and tell of its events

The harness holds the status of every Conversation of the running Emacs, with the reason where no answer came. Where a message or the answer cannot be written to the transcript, it keeps what the transcript lacks while Emacs runs, and sends nothing more in that Conversation. It runs emacs-as-harness-event-functions when a Conversation has started and has its first message, the user sends a message, the model answers, and no answer comes.

Records:
- UC-48: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extensions 1a and 4b but for what the view shows
- BR-47: A Conversation goes on only once its transcript is whole, all but Examples 2 and 3, what the view shows, and a Tool's requests and results
- UI-44: The reply where the model provider gives no answer, the reasons of cases 1 to 4, 7, and 8
- IO-39: The events an Extension can follow, types started, message, answered, and failed
- DD-16: Conversation status, waiting, running, and failed
- ADR-8: Extend the harness with ordinary Emacs Lisp

## Task 7: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, or the directory is in no Project, the harness gives the reply that says so and creates no transcript. Where the user is in no Project, that reply comes first. Where the user cancels, or gives an empty message or one of nothing but spaces and line breaks, it deletes the transcript, and the Conversation is not among those it holds.

Records:
- UC-42: Inspect a project read-only, Main success scenario steps 1–3, and Extensions 1a, 1c, and 2a
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-36: The words that ask the user for a Conversation's first message
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- UL-4: Project
