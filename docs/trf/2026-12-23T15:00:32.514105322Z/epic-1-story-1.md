---
reviewed: false
---

# Tasks

Tasks 1 to 7 are carried out and are not repeated:

- Task 1, naming the Project in the canonical Org transcript: folder 2026-12-23T02:19:47.720350324Z, at ec059d676a62f375188fb921ae4f6b8caf429c6e.
- Task 2, sending the request without waiting: folder 2026-12-23T03:02:50.043451544Z, at cdf1d34; repaired by task 3.
- Task 3, sending the request with the harness's own HTTP client: folder 2026-12-23T04:02:27.108665881Z, at 037cb8b.
- Task 4, asking the user nothing of Emacs's while an answer is awaited: folder 2026-12-23T13:30:52.390291106Z, at 0080b51.
- Task 5, using only the connection the user has settled in Emacs: folder 2026-12-23T14:30:36.337238746Z, at a72f77a and 47ca3ed.
- Task 6, keeping each Conversation's status and telling of its events: this folder, at ab96f9f.
- Task 7, keeping the transcript as it was where writing it fails: this folder, at 4d4c66a.

## Task 8: Start a Conversation with a command

The user runs emacs-as-harness-start-conversation in any buffer of the Project. Where no model is set, or the directory is in no Project, the harness gives the reply that says so and creates no transcript. Where the user is in no Project, that reply comes first. Where the user cancels, or gives an empty message or one of nothing but spaces and line breaks, it deletes the transcript, and the Conversation is not among those it holds. A C-g that comes later, as the message is written, ends nothing: the message is sent.

Records:
- UC-42: Inspect a project read-only, Main success scenario steps 1–3, and Extensions 1a, 1c, and 2a
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-36: The words that ask the user for a Conversation's first message
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- UL-4: Project
- DD-20: Conversation status, running

## Task 9: End the requests under way when the harness is unloaded

To be done before the user story's review. Where the harness is unloaded while a request is under way, the answer is lost, and at the network-security-level low a request still in its handshake is sent to a server whose certificate Emacs does not trust. Unloading ends each such request first.

Records:
- BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule and Example 3
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
- ADR-14: Send provider requests with an HTTP client of the harness's own

## Known gaps until later work

- Until user story 2, nothing asks the user before a provider on another machine is used (BR-39: Nothing goes to another machine without the user's agreement; UI-35: The question before a provider on another machine is used): the message and the Project's AGENTS.md are sent at once to whatever endpoint is set.
- Until epic 2, nothing shows the user an answer, or the reason none came: both are found only in the transcript, in the Session storage root, or not at all for the reason. Until user story 5, a prefix argument changes nothing.

## Questions for the user story's batch

- What is the user told when an answer comes, or none does, while there is no view? UC-48, steps 4 and 1a1, have the harness show the answer and tell the user why there is none, but UI-22: The view of one Conversation, and UI-44: The reply where the model provider gives no answer, give words only within the view. Recommended: no words of their own for the time without a view, but the smallest view of one Conversation, in a plain Buffer that opens once the first message is sent, before the rest of epic 1. ADR-6: Show Conversations with ETAF, apart from the core, says that another view can take ETAF's place.
- Is the user told where an event function signals an error, and in what words? Recommended: yes, in the echo area, since the one who wrote the function has no other way to see it.

## Rare cases, for the user story's review or its questions

- A function of the user's in Emacs's check of a connection that itself waits for over a second: the connection is opened again each second until the time limit.
- A transcript deleted or edited out of its form while its Conversation is open is never whole again, and the Conversation sends nothing more.
- A request of several megabytes to a provider that does not read stops Emacs until the time limit.
- Emacs killed as it writes leaves a file beside the transcript, named after it with a dot and six characters more; nothing removes it.
- A hard link to a transcript no longer names it once an answer is appended.
- A directory that only an old version control system without a repository's root, such as RCS, looks after: Emacs gives an error of its own, and no reply of the harness's.
