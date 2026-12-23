---
reviewed: false
---

# Tasks

Task 1, naming the Project in the canonical Org transcript, is planned in the folder 2026-12-23T02:19:47.720350324Z, is carried out at ec059d676a62f375188fb921ae4f6b8caf429c6e, and is not repeated.

Task 2, sending the request without waiting and appending only an answer, is planned in the folder 2026-12-23T03:02:50.043451544Z. It was done as planned at cdf1d34, but for its test of stored credentials, which was changed since it could pass without testing anything. Its review found faults that come from the url library the plan rested on: only the first request to a provider worked, stored credentials and proxies reached requests that were to have none, and several statuses never ended a request. ADR-14: Send provider requests with an HTTP client of the harness's own, was accepted for it. Its plan stays as written, with `carried-out: false`; task 3 repairs it, and with task 3 carried out nothing of task 2 is left to do.

## Task 3: Send the request with the harness's own HTTP client

Every place that cites a record withdrawn since task 2 cites the one that stands in its place. The request goes over a connection of its own, and nothing of the url library is left in the harness. Every request ends once, with an answer or a reason, and leaves nothing behind. Another request of the same provider is answered as the first was. No proxy and no stored credentials reach a request, and a certificate Emacs does not trust ends it. An answer is appended to the transcript where it is, though the Session storage root was changed since. Two tests send harmless messages to a real server where the environment names one.

Records:
- UC-44: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, Extension 1a, and Variation var 1
- UC-42: Inspect a project read-only, Main success scenario steps 1 and 2, in citations
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-37: Nothing goes to another machine without the user's agreement, the Rule for redirects, and Example 6
- BR-38: Session storage root is configurable through a defcustom
- UI-36: The words that ask the user for a Conversation's first message, in citations
- UI-38: The reply where the model provider gives no answer, the reasons of cases 1 to 4
- IO-22: OpenAI-style raw API interaction messages, Format and Each field but for tools, tool_calls, and key
- DD-17: Provider time limit defcustom
- ADR-5: Send provider requests asynchronously
- ADR-14: Send provider requests with an HTTP client of the harness's own

## Task 4: Keep each Conversation's status, and tell of its events

The harness holds the status of every Conversation of the running Emacs, with the reason where no answer came, and runs emacs-as-harness-event-functions when a Conversation has started and has its first message, the user sends a message, the model answers, and no answer comes.

Records:
- UC-44: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extension 1a
- UI-38: The reply where the model provider gives no answer, the reasons of cases 1 to 4
- IO-39: The events an Extension can follow, types started, message, answered, and failed
- DD-16: Conversation status, waiting, running, and failed
- ADR-8: Extend the harness with ordinary Emacs Lisp

## Task 5: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, or the directory is in no Project, the harness gives the reply that says so and creates no transcript. Where the user is in no Project, that reply comes first. Where the user cancels, or gives an empty message or one of nothing but spaces and line breaks, it deletes the transcript, and the Conversation is not among those it holds.

Records:
- UC-42: Inspect a project read-only, Main success scenario steps 1–3, and Extensions 1a, 1c, and 2a
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-36: The words that ask the user for a Conversation's first message
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- UL-4: Project
