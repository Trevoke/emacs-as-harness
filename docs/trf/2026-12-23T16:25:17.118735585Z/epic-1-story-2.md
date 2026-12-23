---
reviewed: false
---

# Tasks

After each task nothing goes to another machine without the user's agreement: the first asks at every Conversation, and the next two only spare the user a question already answered.

## Task 1: Ask before anything goes to another machine

Before a request goes to an endpoint on another machine, the harness asks the user; until the user agrees, no connection is opened and no name looked up. Where the user does not agree, or quits, nothing is sent, the reason says so, and the message stays in the transcript. Every place that cites UC-49, UC-42, or BR-39 cites the record that stands in its place.

Records:
- BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 and 2
- UI-47: The question before a provider on another machine is used, cases 1 and 2
- UI-44: The reply where the model provider gives no answer, the reason of case 5
- UC-50: Get the model's answer in a Conversation, Extension 1c but for keeping the agreement and for what the view shows
- UC-51: Inspect a project read-only, Main success scenario step 2, the root AGENTS.md that is a symbolic link
- DD-20: Conversation status, asking
- DD-18: Model provider, the one the endpoint and model defcustoms give

## Task 2: Keep the user's agreement in its file

Once the user agrees, the endpoint is added to the file of agreements, and is asked about no more, in this Emacs or a later one, for as long as its line is there. The file is read again before each request to another machine, so a line the user removes holds from the next message.

To look at in its plan: a file with a line edited by hand, without a last newline, or with CRLF; no file; no directory; a file that cannot be read, for which the user is asked; and lines the harness did not write, which stay as they are. The file is at one place under the user's home, so every test that reaches it, the end-to-end tests among them, needs a home directory of its own.

Records:
- IO-36: Where agreements to providers are kept
- BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 3, 4, and 7
- UC-50: Get the model's answer in a Conversation, Extension 1c, keeping the agreement

## Task 3: Tell the user where an agreement cannot be kept

Where the file cannot be written, the message is sent, the user is told, and the agreement holds until Emacs ends.

Records:
- UI-48: The reply where an agreement to a provider cannot be kept
- BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
- UC-50: Get the model's answer in a Conversation, Extension 1c, where the agreement cannot be kept

## Known gaps until later work

- Until epic 2, a message the user did not agree to send cannot be sent again: it stays in the transcript, and the user starts another Conversation (BR-51: Nothing goes to another machine without the user's agreement, Example 5).

## Rare cases, for the user story's review or its questions

Those left of user story 1 are in epic-1-story-1.md in the folder 2026-12-23T16:08:18.917196727Z.

- This machine under another name or address, such as its host name, 0.0.0.0, 127.1, or ::ffff:127.0.0.1, is asked about as another machine is.
- A localhost that the user's system gives another machine's address is not asked about.
- The user leaves the question with M-x top-level, not with C-g: nothing is sent, and the Conversation's status stays asking.
- The harness unloaded while the question is open: nothing is sent, and Emacs gives an error once the user answers.
