---
reviewed: 79f880fe328469912e821342bda43c3fcfcd30fc
---

# Tasks

After each task nothing goes to another machine without the user's agreement: the first asks at every Conversation, and the next two only spare the user a question already answered.

Tasks 1 and 2 are carried out and are not repeated:

- Task 1, asking before anything goes to another machine, at 58932735.
- Task 2, keeping the user's agreement in its file, at c51e433.

## Task 3: Tell the user where an agreement cannot be kept

Where the file cannot be written, the message is sent, the user is told, and the agreement holds until Emacs ends; it is not written later by itself. The reply stays in sight when another message of the harness's follows at once.

Records:
- UI-48: The reply where an agreement to a provider cannot be kept
- BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
- UC-50: Get the model's answer in a Conversation, Extension 1c, where the agreement cannot be kept

## Known gaps until later work

- Until epic 2, a message the user did not agree to send cannot be sent again: it stays in the transcript, and the user starts another Conversation (BR-51: Nothing goes to another machine without the user's agreement, Example 5).

## Question for the user story's review

- An agreement is held in Emacs, the file can be written again, and the user both adds its line by hand and removes it with no message sent between. The harness never saw the line, so the next message is sent without a question, though removing a line withdraws an agreement (IO-36: Where agreements to providers are kept, the paragraph on the writer). Seeing it would mean asking again whenever the file changed at all, against BR-51: Nothing goes to another machine without the user's agreement, Example 8, "asks again only in a later Emacs". Recommended: leave it.

## Rare cases, for the user story's review or its questions

Those left of user story 1 are in epic-1-story-1.md in the folder 2026-12-23T16:08:18.917196727Z.

- This machine under another name or address, such as its host name, 0.0.0.0, 127.1, or ::ffff:127.0.0.1, is asked about as another machine is.
- A localhost that the user's system gives another machine's address is not asked about.
- The user leaves the question with M-x top-level, not with C-g: nothing is sent, and the Conversation's status stays asking.
- The harness unloaded while the question is open: nothing is sent, and Emacs gives an error once the user answers.
- Two Emacsen that add an agreement at the same instant: one of the two can be lost, and its endpoint is asked about again.
- The file of agreements open in a Buffer with changes, and saved after the harness has added to it: Emacs warns, and the agreement is lost where the user saves all the same.
- Emacs started with an empty or relative HOME: ~ is then a folder under the current one, so a Project could bring a file of agreements of its own, and its endpoints would not be asked about.
- A Conversation started with emacsclient -e in an Emacs that has no terminal: the question waits where nobody sees it, and nothing is sent.
