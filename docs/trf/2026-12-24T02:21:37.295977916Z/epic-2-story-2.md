---
reviewed: 302d06f
---

# Tasks

The user writes the next message in the field of the view and sends it, and the model gets it with the messages before it. Where the Conversation is running, or its transcript cannot be written, nothing is sent and the text stays in the field. Tool calls that were interrupted get their error first. A user who did not agree to a provider is asked again.

What was looked at first, as ADR-15 asks: the field of ERC, rcirc, and comint, in the knowledge base, emacs-text-views.org, "A field below the messages is text after a marker, and undo in it needs care".

## Task 1: Send a Conversation a further message

The core gets the documented function with which an Extension sends a message. It says whether the message was sent, or why not, and first gives each interrupted Tool call its error. Nothing shows it to the user yet. Its plan is epic-2-story-2-task-1.md.

Records:
- IO-58: What an Extension can do with a Conversation, Format, send, and Each field: text, written, not-open, empty, running, and unwritten
- UC-57: Follow several Conversations at once, Main success scenario steps 3 and 4, and Extensions 3a and 3b, what is sent
- UC-59: Get the model's answer in a Conversation, Extension 1d
- BR-54: Every Tool call has an answer before the model is sent more, all but Example 3
- IO-51: Tool interaction messages, Each field: message, the words for an interrupted Tool call
- IO-23: Canonical transcript Tool call encoding, the paragraph on the writer
- BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3
- BR-51: Nothing goes to another machine without the user's agreement, Example 5
- BR-53: A model that keeps requesting Tools is stopped, Example 3
- IO-57: The events an Extension can follow, Each field: type, message
- UI-43: The reply where a transcript cannot be written

## Task 2: Write and send the message in the view

The view gets a field below its messages, in which the user writes the next message, and from which C-c C-c sends it. What the review of user story 1 left over comes first. The view follows the newest text only while point is at its end, once the record that says so is accepted. Its plan is epic-2-story-2-task-2.md.

Records:
- UI-68: The view of one Conversation, the field and its first case, and how the view follows the newest text
- UC-57: Follow several Conversations at once, Main success scenario step 3, and Extensions 3a and 3b
- IO-58: What an Extension can do with a Conversation, send
- ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
- ADR-16: Build the harness's own features as Extensions, Decision

## Task 3: Tell of a reply out of sight, and ask before a message not sent is lost

The view's Buffer is shown as modified while its field holds a message, and the user is asked before such a view is killed. The notice of an answer is given also where the view is selected and the reply is out of sight. The citations follow TRF-48 and TRF-49. Its plan is epic-2-story-2-task-3.md.

Records:
- UI-72: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified", and "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
- UI-71: The question before a view with a message not sent is killed
- UC-60: Follow several Conversations at once, Extension 3c
- UI-70: The notice that a Conversation has its answer, or gets none, the clause on the selected window
- IO-59: What an Extension can do with a Conversation, Each field: view and end
- ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
- ADR-16: Build the harness's own features as Extensions, Decision

## Task 4: Ask before Emacs is quit with a message not sent

Where the user quits Emacs while a view holds a message, they are asked once, however many views do. The citations follow TRF-50. Its plan is epic-2-story-2-task-4.md.

Records:
- UI-73: The question before a message not sent is lost, case 1
- UC-61: Follow several Conversations at once, Extension 3c

No later task is foreseen.

## Known gaps until later work

- Until user story 3, a Conversation whose view the user closed gets no further message, except from an Extension.
- Until user story 4, the view has no key that stops its Conversation; the command that stops one serves.
- Until user story 5, a Tool call that was interrupted because Emacs ended gets no error, since no Conversation is resumed. (BR-54, Example 3.)
