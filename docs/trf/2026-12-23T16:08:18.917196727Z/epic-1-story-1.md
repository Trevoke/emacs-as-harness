---
reviewed: 1775ceb4f6d006eb1d328c3705804d43c7537241
---

# Tasks

Tasks 1 to 9 are carried out and are not repeated:

- Task 1, naming the Project in the canonical Org transcript: folder 2026-12-23T02:19:47.720350324Z, at ec059d676a62f375188fb921ae4f6b8caf429c6e.
- Task 2, sending the request without waiting: folder 2026-12-23T03:02:50.043451544Z, at cdf1d34; repaired by task 3.
- Task 3, sending the request with the harness's own HTTP client: folder 2026-12-23T04:02:27.108665881Z, at 037cb8b.
- Task 4, asking the user nothing of Emacs's while an answer is awaited: folder 2026-12-23T13:30:52.390291106Z, at 0080b51.
- Task 5, using only the connection the user has settled in Emacs: folder 2026-12-23T14:30:36.337238746Z, at a72f77a and 47ca3ed.
- Task 6, keeping each Conversation's status and telling of its events: folder 2026-12-23T15:00:32.514105322Z, at ab96f9f.
- Task 7, keeping the transcript as it was where writing it fails: folder 2026-12-23T15:00:32.514105322Z, at 4d4c66a.
- Task 8, starting a Conversation with a command: folder 2026-12-23T15:00:32.514105322Z, at d06cc94.
- Task 9, ending the requests under way when the harness is unloaded: folder 2026-12-23T15:00:32.514105322Z, at 1775ceb.

## Task 10: Tell the user which function that follows events failed

A function on emacs-as-harness-event-functions that signals an error, or in which the user quits, is named to the user in the echo area with what went wrong; the functions after it are run, and the Conversation goes on. Until now a quit there left the Conversation running for good, with its message not sent. The test of the reply where there is no Project fails where the directory is not shortened. Every place that cites UC-48 cites UC-49.

Records:
- UI-46: The reply where a function that follows events fails
- IO-47: The events an Extension can follow, the paragraph on the writer
- UC-49: Get the model's answer in a Conversation, Main success scenario step 1
- UI-34: The reply where there is no Project

## Task 11: Give notice in the echo area of an answer, or of none

Once the model has answered, no answer comes, or the transcript cannot be written, a notice in the echo area says so, with the first line of the Conversation's first message.

Records:
- UI-45: The notice that a Conversation has its answer, or gets none, all but the clause on the selected window
- UI-44: The reply where the model provider gives no answer, the reasons of cases 1 to 4, 7, and 8
- UC-49: Get the model's answer in a Conversation, Main success scenario step 4 but for the Snapshot and the view, and Extensions 1a, 3b, and 4b but for what the view shows

## Known gaps until later work

- Until user story 2, nothing asks the user before a provider on another machine is used (BR-39: Nothing goes to another machine without the user's agreement; UI-35: The question before a provider on another machine is used): the message and the Project's AGENTS.md are sent at once to whatever endpoint is set.
- Until epic 2, the user reads an answer in the transcript the notice names. Until user story 5, a prefix argument changes nothing.

## Rare cases, for a later user story or its questions

- A notice that comes while a key such as C-x is begun, or during an incremental search, takes the place of what the echo area showed; the key or the search goes on, and the search shows itself again at the next key. In the minibuffer the notice stands in brackets after what the user types, until the next key.
- A function that follows events and runs for 8 seconds, with C-g typed twice, brings up Emacs's emergency escape.
- A transcript that cannot be created, or an AGENTS.md that cannot be read, gives only Emacs's own error.
- A transcript open in Emacs and edited by hand is saved over an answer that came since, once the user has said yes to Emacs's warning.
- The harness unloaded while a transcript lacks an answer it could not write: the answer is lost, though BR-50: A Conversation goes on only once its transcript is whole, has it kept while Emacs runs.
- The harness unloaded while the user is asked for the first message: Emacs gives an error once the user answers, and the transcript is deleted.
- A function of the user's in Emacs's check of a connection that itself waits for over a second: the connection is opened again each second until the time limit.
- A transcript deleted or edited out of its form while its Conversation is open is never whole again, and the Conversation sends nothing more.
- A request of several megabytes to a provider that does not read stops Emacs until the time limit.
- Emacs killed as it writes leaves a file beside the transcript, named after it with a dot and six characters more; nothing removes it.
- A hard link to a transcript no longer names it once an answer is appended.
- A directory that only an old version control system without a repository's root, such as RCS, looks after: Emacs gives an error of its own, and no reply of the harness's.
