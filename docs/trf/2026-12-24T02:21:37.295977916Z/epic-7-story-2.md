---
reviewed: false
---

# Tasks

An outline, but for the tasks up to 8, whose plans are epic-7-story-2-task-1.md to epic-7-story-2-task-8.md, with epic-7-story-2-task-4b.md after the fourth. Task 4b came in with TRF-96, after the first four were carried out; those cite the records that stood then. Each other task gets its plan once the one before it is carried out. After each the harness is whole, and can be used as it is.

## What is riskiest, and where it is settled

- **A message half there that is taken for whole.** What has come is kept apart from the Conversation's messages, in a place nothing else reads: not the Tools, not the question, not the Snapshot, not the next request, not the count of answers, not a fork. One function alone makes a message of it, whole or cut off, and it is called once. Task 3 makes a cut-off message something each reader of messages knows, before task 5 makes the first one. (**BR-87: A model's message counts only once it is whole**, Rule.)
- **A stop or a quit in the middle.** Every end of a request goes through that one function: whole, broken off, an error, the time limit, a stop, a quit, an error of the harness's own. Tasks 5 and 6.
- **A stream that disturbs.** Only the new text is inserted, at its place; nothing that stands is taken out and put in again. Now `emacs-as-harness-views--put` takes out an item that differs and inserts it anew, and with it would go point and selection inside the growing message. Task 8, which has the trial with keys.
- **Emacs standing still.** One event at most ten times a second for each Conversation, for all that came since; a view in no window is brought up to date as any other, in about 1 ms; the list of Conversations passes over these events. Measured before the records were written: an update takes 6 to 37 ms, 47 at most, with 400 messages, of which plain insertion is 4 to 18, and reading 20,000 pieces takes half a second in all. Several views in sight at once are to be measured in task 8.
- **A key in an error piece.** It goes through what an HTTP error goes through now, and what has come stays out of the timers' reach, as `docs/knowledge-base/emacs-http-clients.org`, "Where a key shows that a response repeats", has it. Task 5.

## Task 1: The time limit starts again with whatever comes

The limit is on nothing coming, for each response, whole or in pieces. The time limit of a Tool's operation stays. Size: small.

Records:
- DD-27: Provider time limit defcustom
- UC-101: Get the model's answer in a Conversation, Extension 1a

## Task 2: Thinking is kept, and shown folded

Still with whole responses, so it can be tried by itself. The thinking is read under either name, written to the transcript, taken over by a resume and a fork, and never sent. In the view it is one line that TAB opens, above the text or the Tool requests it led to; it folds with the Tool lines where two or more of those fold. Size: medium.

Records:
- IO-114: OpenAI-style raw API interaction messages, Each field: reasoning_content
- IO-115: Canonical transcript message encoding, Each field: thinking
- IO-117: What an Extension can do with a Conversation, Each field: thinking
- UI-153: The view of one Conversation, cases 8 and 10
- SG-2: Colours of the view of a Conversation, the model's thinking

## Task 3: A message that was cut off is one the harness knows

Read from a transcript, since nothing makes one yet: shown with "Cut off here.", sent with its text alone, or not at all without text, and no answer. So it has no Snapshot, no fork begins at it, and it does not count in the names of Snapshots. Size: small, with a table of every place that asks whether a message is an answer.

Records:
- BR-87: A model's message counts only once it is whole, Rule, and Examples 2 and 3
- IO-115: Canonical transcript message encoding, Each field: cut_off
- IO-114: OpenAI-style raw API interaction messages, "An assistant message that was cut off"
- UI-153: The view of one Conversation, case 11

## Task 4: Pieces are read into a message

A reader by itself, which nothing calls yet: it takes bytes as they come, and gives what the message holds so far and whether it is whole, cut off, or an error. Tests split the bytes anywhere, also inside a character and a line break; Tool calls with and without an index, interleaved; comments, CRLF, empty choices, unknown fields, an event out of the form, [DONE] alone, a finish_reason alone. Size: medium.

Records:
- IO-113: OpenAI-style raw API response in pieces
- IO-114: OpenAI-style raw API interaction messages, Format

## Task 4b: What the harness accepts of a response

TRF-96 for whole responses, transcripts, and the reader of pieces: null for a field left out, a refusal, an error with status 200, "(The model wrote no text.)" for an answer without text, and events as the HTML standard has them. By TRF-97, an empty finish_reason counts as none, and some have the message cut off: the provider broke off, or the model ran out of tokens. With it, a test that failed now and then. Size: medium.

Records:
- UI-156: The reply where the model provider gives no answer, cases 2, 12, and 13
- IO-124: OpenAI-style raw API interaction messages, Each field: content, refusal, error, and finish_reason
- IO-121: Canonical transcript message encoding, Each field: content
- IO-125: OpenAI-style raw API response in pieces
- IO-123: OpenAI-style raw API error response
- BR-88: A provider's key goes to that provider alone, Rule

## Task 5: The harness asks for pieces, and keeps what came where they break off

`emacs-as-harness-streaming` comes in, true by default. The message still shows only once it is whole, or cut off. A provider that sends it whole all the same is read as before. Where the message is cut off, by the connection, an error, the time limit, an event out of the form, or its finish_reason, the text and the thinking are written as cut off, its Tool requests are dropped, and the reply says why. Once the message is whole, the usage is waited for no longer than the limit, and nothing of that wait can cut the message off. Size: medium, and the one to review by its faults: a Tool request that ends one byte early asks nothing and does nothing.

Records:
- DD-26: Streaming defcustom
- IO-125: OpenAI-style raw API response in pieces, the paragraph on when a message is whole
- IO-124: OpenAI-style raw API interaction messages, Each field: stream
- UC-101: Get the model's answer in a Conversation, Extensions 1a, 1e, and 3d
- BR-87: A model's message counts only once it is whole, Example 1
- BR-88: A provider's key goes to that provider alone, Rule and Examples 2 and 3
- UI-156: The reply where the model provider gives no answer, cases 11 and 13

## Task 6: A stop and a quit keep what came

A stop, and a quit by a function on `kill-emacs-hook` that asks nothing and signals nothing. Also where the transcript cannot be written, where a question of another Conversation is open, and where the message is whole and its Snapshot is still being made: that one is written whole, not as cut off. Size: small.

Records:
- UC-101: Get the model's answer in a Conversation, Extensions 1b, 1e, and 3b
- BR-87: A model's message counts only once it is whole, Examples 2, 3, and 5
- IO-121: Canonical transcript message encoding, the paragraph on the writer

## Task 7: The core tells of what comes

The event writing, at most ten times a second for each Conversation and never after the message's end, and what has come among what is shown. The list of Conversations passes over it, and so does the view until task 8; an Extension can follow it at once. What is shown of the messages before it is no longer made anew with each reading. Size: small.

Records:
- IO-116: The events an Extension can follow, Each field: type, and the paragraph on the writer
- IO-117: What an Extension can do with a Conversation, Each field: shown and cut-off

## Task 8: The view shows the message as it grows

New text goes in at its place, and point, selected text, the field, undo, folds, and an open question stay as they are. Thinking can be opened and closed while more comes. A text that looks like the harness's question approves nothing. Tried first on a copy, with keys pressed while text comes, in a graphical frame and in a terminal, and timed with several views in sight. What it can rest on is in epic-7-story-2-task-7.md, "What task 8 can rest on". Size: one sitting; its plan tried it, and leaves it one task.

Records:
- UI-153: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field", and case 10
- BR-87: A model's message counts only once it is whole, Example 4
- UI-152: The question before the running Emacs is changed
- UC-61: Follow several Conversations at once
- ADR-19: Show a Conversation as ordinary Emacs text, apart from the core

## Task 9: The words elsewhere

What epic-6-story-1-task-6.md left in its step 7 and under "The lesson", so that it is written once. The user's marks and notes in QA.org stay word for word.

- `QA.org`: new items for the growing answer, the thinking, a stop in the middle, and the small points of user story 1; "An answer comes whole, not word by word."; the wish for an answer that appears as it is written; State lines under the user's notes on streaming and on thinking; `emacs-as-harness-streaming` among the settings, whose number and whose words on `provider-seconds` change.
- `site/index.html`: "Answers come whole, not word by word."; the three pictures of a view, taken anew from the harness; the sentence that says when the old ones were taken goes.
- The lesson, `site-src/extend/` and the page made of it: the trial again at the revision then, and the build, as that plan lists. A fresh subagent reads its lines against their evidence.

Records:
- UI-153: The view of one Conversation
- UI-152: The question before the running Emacs is changed
- UI-149: The question before an Extension of one file is loaded
- DD-26: Streaming defcustom
- DD-27: Provider time limit defcustom
