---
reviewed: false
---

# User stories

A record named with sections is reified by a user story in those sections only.

User story 1, starting a Conversation and going on using Emacs while its model answers, is carried out and reviewed: folder 2026-12-23T16:08:18.917196727Z.

User story 2, being asked before anything goes to another machine, is carried out and reviewed: folder 2026-12-23T16:25:17.118735585Z.

User story 3, having the model inspect the Project's files, is carried out and reviewed: folder 2026-12-23T20:56:31.471375944Z.

User story 4, having the model inspect the running Emacs, is carried out and reviewed but for task 5, below: folder 2026-12-23T22:27:47.156442068Z.

User story 5, choosing a model provider from the list of providers, is carried out and reviewed: folder 2026-12-23T23:44:01.830845674Z.

## User story 4: Have the model inspect the running Emacs

The model lists and reads Buffers, and describes commands, functions, variables, and keys, without calling or setting anything. What is left is task 5: it reads no minibuffer, where the user may be typing a passphrase.

Records:
- UC-55: Get the model's answer in a Conversation, Main success scenario step 2, the running Emacs
- BR-57: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Example 5
- IO-54: Arguments and results of the inspection Tools, read_buffer
- ADR-15: Use what Emacs and its packages have before writing our own, for the Tools

## What epic 1 has left after task 5

1. The review of task 5, which closes user story 4.
2. The epic's reification checks, written once, in epic-1-checks.md in this folder, from the records epics.md names for epic 1.
3. The epic's reification review.
4. The list below, put before the record keeper.

## For the record keeper at the epic's end

These still hold. They are chosen because they touch what is sent, a key or a password, the user's files, or Emacs standing still, or because a user is likely to meet them. The files named hold the others, which are rarer.

Known gaps:
- Until epic 2, the user reads an answer only in the transcript the notice names. (S1)
- Until epic 2, a message the user did not agree to send cannot be sent again; the user starts another Conversation. (S2)
- Until epic 2, what the model requests, and what it says beside a request, are seen only in the transcript. (S3, S4)
- Until epic 2, the user reads which provider answers nowhere but in the question. (S5)
- By the record keeper's choice, describe_symbol gives every variable's value, a key or a password among them. (S4)
- By the record keeper's choice, read_file and read_code give a file of passwords that is in the Project. (S4)

What is sent, and keys and passwords:
- A password in a Buffer that visits no file of passwords, as where the user copied it there, is given to the model. (S4)
- A file of auth-sources on another machine, by TRAMP, is not recognised as one of passwords. (S4)
- A provider that repeats the key inside an ordinary answer has it in the transcript. (S5)
- A key with a quotation mark or a backslash can show in an error of the harness itself. (S5)
- With debug-on-signal set, Emacs's *Backtrace* can hold the key where the harness itself fails. (S5)
- A localhost that the user's system gives another machine's address is not asked about. (S2)
- An agreement the harness holds because its file could not be written lasts, though the user adds its line and removes it again with no message sent between; the plan recommended leaving it. (S2)
- A hard link in the Project to a file outside it is read as a file of the Project. (S3)

The user's files and transcripts:
- A transcript deleted or edited out of its form while its Conversation is open is never whole again, and the Conversation sends nothing more. (S1)
- A transcript the user edited in Emacs is saved over an answer that came since, once they say yes to Emacs's warning. (S1)
- The harness unloaded while a transcript lacks an answer it could not write loses that answer. (S1)
- A transcript that cannot be created, or an AGENTS.md that cannot be read, gives only Emacs's own error. (S1)

Emacs standing still:
- A request of several megabytes to a provider that does not read stops Emacs until the time limit. (S1)
- An Extension's Tool that keeps Emacs busy without waiting stops it until C-g, also after the time limit. (S3)
- A key function that waits for a program outside Emacs, such as pinentry, stops Emacs meanwhile; C-g leaves it. (S5)
- Listing the files of a very large Project, or reading a file of hundreds of megabytes, holds Emacs up for a moment; C-g ends the Tool. (S3)

Likely to be met:
- A Project on another machine, by TRAMP: its file Tools give an error. (S3)
- A line of more than 100,000 characters cannot be read with read_file. (S3)
- This machine under another name, such as its host name, is asked about as another machine is. (S2)
- A key changed in ~/.authinfo is used only after two hours, or once the user calls auth-source-forget-all-cached. (S5)
- While the user is in a minibuffer, a question about a provider, of a key function, or of a Tool cannot be asked unless enable-recursive-minibuffers is set. (S3, S5)
- Stopping a Conversation closes the connection; whether the provider then stops working, and charging, is its affair. (S3)
- With fido-mode or the like, RET with nothing typed stops the newest Conversation. (S3)

The files:
- S1: docs/trf/2026-12-23T16:08:18.917196727Z/epic-1-story-1.md
- S2: docs/trf/2026-12-23T16:25:17.118735585Z/epic-1-story-2.md
- S3: docs/trf/2026-12-23T20:56:31.471375944Z/epic-1-story-3.md
- S4: docs/trf/2026-12-23T22:27:47.156442068Z/epic-1-story-4.md
- S5: docs/trf/2026-12-23T23:44:01.830845674Z/epic-1-story-5.md
