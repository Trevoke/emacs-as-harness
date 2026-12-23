---
reviewed: false
---

# Tasks

Tasks 1 to 5 are carried out and are not repeated:

- Task 1, naming the Project in the canonical Org transcript: folder 2026-12-23T02:19:47.720350324Z, at ec059d676a62f375188fb921ae4f6b8caf429c6e.
- Task 2, sending the request without waiting: folder 2026-12-23T03:02:50.043451544Z, at cdf1d34; repaired by task 3.
- Task 3, sending the request with the harness's own HTTP client: folder 2026-12-23T04:02:27.108665881Z, at 037cb8b.
- Task 4, asking the user nothing of Emacs's while an answer is awaited: folder 2026-12-23T13:30:52.390291106Z, at 0080b51.
- Task 5, using only the connection the user has settled in Emacs: folder 2026-12-23T14:30:36.337238746Z, at a72f77a and 47ca3ed.

## Task 6: Keep each Conversation's status, and tell of its events

A Conversation in the running Emacs has its messages, its transcript, and a status. What cannot be written to the transcript is kept while Emacs runs, and nothing is sent until the transcript holds it. The harness runs emacs-as-harness-event-functions when a Conversation has started and has its first message, its model answers, no answer comes, and its transcript cannot be written.

Records:
- UC-48: Get the model's answer in a Conversation, Main success scenario steps 1 and 4, and Extensions 1a and 4b but for what the view shows
- BR-50: A Conversation goes on only once its transcript is whole, all but Examples 2 to 4 and what the view shows
- BR-48: Emacs asks the user nothing of its own accord while a model answers, in citations
- IO-47: The events an Extension can follow, types started, answered, failed, and unwritten
- DD-20: Conversation status, waiting, running, and failed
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

## Task 8: Keep the transcript as it was where writing it fails

Appending writes the whole transcript again in its place, so a write that fails midway, as on a full disk, leaves only a part of it. The harness writes it beside the transcript first, and puts it in the transcript's place once it is whole; a transcript the user has made read-only is still not written to.

Records:
- BR-50: A Conversation goes on only once its transcript is whole, Rule
- ADR-1: Use an Org-native canonical transcript

## Rare cases, for the user story's review or its questions

- Unloading the harness while a request waits: Emacs then asks about that connection.
- A function of the user's in Emacs's check of a connection that itself waits for over a second: the connection is opened again each second until the time limit.
- An event function that signals an error is passed over without a word to the user, since no record gives any.
- A transcript deleted or edited out of its form while its Conversation is open is never whole again, and the Conversation sends nothing more.
- A request of several megabytes to a provider that does not read stops Emacs until the time limit.
