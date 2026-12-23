---
reviewed: false
---

# Tasks

After each task nothing goes to another machine without the user's agreement: the first asks at every Conversation, and the next two only spare the user a question already answered.

Task 1, asking before anything goes to another machine, is carried out at 58932735 and is not repeated.

## Task 2: Keep the user's agreement in its file

Once the user agrees, the endpoint is added to the file of agreements, and is asked about no more, in this Emacs or a later one, for as long as its line is there. The file is read again before each request to another machine, so where the user removes its line, they are asked again from the next message on. What else the file holds stays as it is.

Records:
- IO-36: Where agreements to providers are kept
- BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 3, 4, and 7
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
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
- Two Emacsen that add an agreement at the same instant: one of the two can be lost, and its endpoint is asked about again.
- The file of agreements open in a Buffer with changes, and saved after the harness has added to it: Emacs warns, and the agreement is lost where the user saves all the same.
