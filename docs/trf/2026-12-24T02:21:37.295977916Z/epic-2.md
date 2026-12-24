---
reviewed: false
---

# User stories

TRF-45, accepted as version 2026-12-24T03:27:55.713527861Z, answers the questions below; names of records in later user stories may be superseded, and each user story is brought up to the standing records when its turn comes.

A record named with sections is reified by a user story in those sections only. A user story's review is made once, when its last task is carried out; the epic's reification checks are written once, at its end.

ADR-6: Show Conversations with ETAF, apart from the core, ADR-15: Use what Emacs and its packages have before writing our own, and ADR-16: Build the harness's own features as Extensions, hold for every user story here. The views are a file of their own beside the core; the core, its tests, and the notices go on working where ETAF is not installed.

Under each user story, the records that can be shown with Emacs alone and a made-up model provider on this machine are told from those that need ETAF. None needs another machine.

## User story 1: Read an answer in a view

The user starts a Conversation, and its view opens. The view shows the status, the user's and the assistant's messages in order, and a line for each Tool request, and it follows the newest text until the user scrolls away. Where no answer comes, or the transcript cannot be written, the view says so after the last message. While the view is in the selected window, the notice is not given. This is the earliest the user can use: until now an answer is read in the transcript. The field for the next message comes with user story 2.

Records:
- UC-56: Inspect a project read-only, Main success scenario step 2, the view
- UC-55: Get the model's answer in a Conversation, Main success scenario step 4, the view, and Extensions 1a, 1c, 3b, 3c, 3d, and 4b, what the view shows
- BR-50: A Conversation goes on only once its transcript is whole, what the view shows
- UI-22: The view of one Conversation, all but the field and its two cases
- UI-54: The reply where the model provider gives no answer, all but its reasons
- UI-43: The reply where a transcript cannot be written
- UI-45: The notice that a Conversation has its answer, or gets none, the clause on the selected window

With Emacs alone: the words of UI-22, UI-54, and UI-43, and the clause of UI-45. With ETAF: the rest.

## User story 2: Send a further message from the view

The user writes the next message in the field of the view and sends it, and the model gets it with the messages before it. Where the Conversation is running, or its transcript still cannot be written, nothing is sent and the text stays in the field. Tool calls that were interrupted get their error first. A user who did not agree to a provider is asked again.

Records:
- UC-32: Follow several Conversations at once, Main success scenario steps 3 and 4, and Extension 3a
- UC-55: Get the model's answer in a Conversation, Extension 1d
- BR-54: Every Tool call has an answer before the model is sent more, all but Example 3
- IO-51: Tool interaction messages, Each field: message, the words for an interrupted Tool call
- BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3
- BR-51: Nothing goes to another machine without the user's agreement, Example 5
- BR-53: A model that keeps requesting Tools is stopped, Example 3
- UI-22: The view of one Conversation, the field and its first case
- IO-47: The events an Extension can follow, type message

With Emacs alone: all but UI-22. With ETAF: UI-22.

Questions 1, 2, and 3 of the batch below bear on it.

## User story 3: Follow every Conversation in a list

The user opens the list, sees every Conversation of the running Emacs under its Project with its status, kept up to date, and opens the view of any with RET. A view that was closed is opened again from here.

Records:
- UC-32: Follow several Conversations at once, Main success scenario steps 1 and 2
- UI-13: The list of Conversations, all but forks

With Emacs alone: which lines the list has, and their order. With ETAF: the list itself.

Questions 4 and 5 bear on it. The list has to keep point on its line as others come above it, since user story 4 stops what is at point (knowledge base, etaf.org, "A line that comes above moves point to another line's Host").

## User story 4: Stop a Conversation from its view or its line

The command that stops a Conversation, there since epic 1, stops the one whose view it is run from, or the one on whose line in the list point is, and asks nothing.

Records:
- UC-55: Get the model's answer in a Conversation, Extension 1b, from the view and the list
- UI-49: The command that stops a Conversation, its view and its line in the list

With Emacs alone: which Conversation is stopped, where a Buffer says whose view it is. With ETAF: the line in the list.

Questions 6 and 7 bear on it.

## User story 5: Resume a Conversation of an earlier Emacs

The user chooses among the Conversations of the Project whose transcripts are in the Session storage root. The harness reads the transcript back, lists the Conversation, and opens its view; it waits for the user, or is failed where its last message has no answer. A transcript out of its form is named with the line, and nothing is opened. Tool calls Emacs ended before get their error with the next message.

Records:
- UC-30: Resume a conversation
- UI-9: The command that resumes a Conversation
- UI-12: The reply where a transcript cannot be read
- BR-54: Every Tool call has an answer before the model is sent more, Example 3

With Emacs alone: all but the opening of the view.

Questions 4, 5, 8, 9, and 10 bear on it. The trial for it: knowledge base, emacs-org-element.org.

## Questions for the record keeper, in one batch

None bears on user story 1.

1. **Which key sends?** UI-22: The view of one Conversation, has a field and names no key. Example: the user types two lines and wants to send them. Recommended: C-c C-c sends, as where Emacs sends a mail, and RET puts in a new line. Needs UI-22 to say so.
2. **What does sending an empty field do?** UI-36: The words that ask the user for a Conversation's first message, counts spaces and line breaks as empty, for the first message alone. Example: the field holds one blank line, and the user presses C-c C-c. Recommended: nothing is sent or written, the field stays as it is, and nothing is said. To try again after a failure, the user sends a message of a few words, such as "go on". Needs UC-32: Follow several Conversations at once, an extension at step 3.
3. **When does the field keep its text?** UI-22 says "where a message is not sent". UC-32, step 3, writes the message to the transcript first, and only then may the provider not be reached, or the user not agree to it. Example: the user sends "And in org-mode?", answers no to the question about work, and the message is in the view and in the transcript. Recommended: the field is then empty, since the message is in the Conversation and goes with the next one; it keeps its text only where nothing was written: the Conversation is running, the field is empty, or the transcript cannot be written. Needs UI-22 to say so.
4. **What tells a view that a status changed?** IO-47: The events an Extension can follow, has no event for a question that opens or is answered, nor for a Conversation resumed; ADR-16: Build the harness's own features as Extensions, has the views use only what an Extension can. Example: a Conversation waits for the user's yes or no, and its line in the list still says running, not asking. Recommended: two more types in IO-47: status, told when the status changes and no other type tells of it, and resumed.
5. **What does "the newest first" order by?** UI-13: The list of Conversations, UI-9: The command that resumes a Conversation, and UI-50: The words that ask which Conversation to stop, say it and no more. Example: the user started A, then B, and A has just answered. Recommended: in the list and where Emacs asks which to stop, the one opened last comes first, so B, and lines do not jump about as answers come; where Emacs asks which to resume, the one whose transcript changed last.
6. **What does the stop command do in the view of a Conversation that is not running, while another runs?** UI-49: The command that stops a Conversation, and UI-51: The reply once a Conversation is stopped, do not say. Example: the user runs it in the view of B, which waits, while A runs. Recommended: it stops none and says "This Conversation is not running."; the same on its line in the list. Needs a case in UI-51.
7. **Does stopping get a key?** UI-49 names a command alone. Example: a model reads the wrong files, and the user types M-x emacs-as-harness-stop-conversation. Recommended: C-c C-k in the view and in the list, the key that stops a compilation in Emacs. In the field ETAF otherwise has that key put back the text the field had before, so what the user typed would be lost. Needs UI-49 to name it.
8. **What does Emacs ask when the user resumes, and what where there is nothing to resume?** UI-9 has the command alone. Example: `Resume which Conversation? Inspect this project (2026-12-24 14:05, ses_123)`. Recommended: those words, with the first message as UI-45 cuts it, the time the transcript last changed, and the session_id; and "No Conversation to resume in [project directory's name]." where the Project has none. Needs a UI record.
9. **Which model provider answers a resumed Conversation?** BR-36: The default provider answers unless the user chooses another, settles it for one that is started; the transcript names no provider. Example: a Conversation was held with work; the user resumes it, and the default provider is another. Recommended: as at the start: the default one, a prefix argument asks, and so does having no model set. Everything in the transcript may then go to another provider than before; a provider on another machine that the user has not agreed to is asked about, as ever (BR-51: Nothing goes to another machine without the user's agreement). Needs UC-30: Resume a conversation, BR-36, and UI-9 to say so.
10. **What does the view say of a resumed Conversation that failed?** UC-30, Extension 2b, opens it as failed; UI-54: The reply where the model provider gives no answer, needs a reason, and the transcript keeps none. Example: Emacs was closed while the model worked. Recommended: the status says failed, no reply stands after the last message, and nothing is sent until the user sends a message. Needs a sentence in UI-54.

## Rare cases, for later

- A Conversation resumed in two running Emacsen: both write to its transcript, and neither knows of what the other wrote.
- A Project moved to another directory: its earlier Conversations are not offered, since their transcripts name the old one.
- A graphical Emacs without a font for Chinese cannot open a view; the notice is given, and the answer is in the transcript (knowledge base, etaf.org).
- A model that requests an operation whose name holds a line break, which no Tool can have (IO-40: The form that declares a Tool, Each field: name): its line in the view takes two.
- Text scrolled out of a view is not found by a search in it; ADR-6, Consequences, has that done in the transcript.
- With Emacs itself not in front, and the view in its selected window, no notice is given of an answer.

## What the record keeper answered

On 2026-12-24 the record keeper agreed to the recommended answer of all ten questions, to a record of its own for the function by which an Extension reads a Conversation, and to ETAF being kept beside this repository for the tests, in ../emacs-taf, at revision bbcfcb0. The answers stand once the proposal that holds them is accepted.

On 2026-12-24 the record keeper also agreed that the view of a Conversation follows the newest text only while point is at its end, and otherwise stays still until the user is at the end again. This stands once a successor of UI-67 that says so is accepted.

## What is left for the close of epic 2

- User story 5: its tasks 1 to 3, then its reification review.
- The epic's reification checks, epic-2-checks.md: written by a fresh subagent from the records that stand then, resuming after Emacs was ended and the views at the size of a terminal among them.
- The checks run on the reification, in an Emacs with a HOME of its own, those that need a screen in a terminal; what fails is fixed by a task of the user story that holds its cause.
- The epic's reification review, by a fresh reviewer, from the end of epic 1 on, but for the commits of epic 5, story 1, which has its own; then the revision in the front matter here.
- For the record keeper at the epic's end: the known gaps and inferences of its user stories that touch what is sent, what could be lost, or what a user is likely to meet, in one list.

## For the record keeper at the close of the epic

Found as the checks were written; none stops the work.

1. DD-20, status: where a Conversation ends without an answer, UC-59 has it wait for the user in 1b, 3b, 3c, and 3d, and DD-20 calls it failed. Recommended: a successor of DD-20 that names the cases, as built.
2. UI-70: a message that again cannot be written, sent from the selected view, gets no notice, though BR-50, Example 3, has the user told again. Recommended: "Not written:" is always given for a message the user just sent.
3. IO-51, message: the words for an interrupted Tool call name a stop and Emacs ending, not a transcript that could not be written, which BR-54 covers. Recommended: add it.
4. UI-64: a provider's message that ends in a full stop gets a second one by its words, and one in its example. Recommended: one sentence.
5. UI-83: a transcript with no message of the user. Recommended: it is not offered.
6. UI-63 and UI-66: the stop command in the list with point on no Conversation's line. Recommended: it stops none, and says so.
7. ADR-20: the version of ETAF is stated in the header of emacs-as-harness-list.el. Recommended: leave it there, and say so in the record at its next change.

The reification checks 1 to 36 passed on 7abdbb9. Check 37 is the record keeper's. In check 32, "the second message" means the model's answer. Left for the close: the review of the epic as a whole.

## Found by the review of the epic at 55810af, fixed in cfaa601

1. A long message sent after a failure freezes Emacs: `replace-region-contents` in emacs-as-harness-views.el compares the reply with it, 4.4 s for 100 KB, and C-g may not help. Against UC-59, step 1. Its MAX-SECS alone does not mend it, since Emacs looks at the clock too seldom; MAX-COSTS with it does; emacs-text-views.org is to be corrected, since its time holds only for texts that differ little.
2. The list groups Conversations of one Project apart where it was reached by a symbolic link, and resuming does not. The list is to compare as resuming does; the root kept in the transcript stays as it is. (UI-13)
3. The list is found by its Buffer's name, and stands still once that is renamed. (UI-13)
4. `M-x emacs-as-harness-views-mode` in a view breaks it: `:interactive nil`. (UI-80)
5. A comment in emacs-as-harness-views.el, "A space stands for…", is no citation.
6. Two tests of the list say nearly the same: one goes.

Not done: `erc-update-undo-list` in place of our own function, since loading ERC in the user's Emacs runs whatever they have set up for it. For the record keeper at the close: about 45 of the list's 180 lines only work around ETAF (ADR-20), to be weighed before another panel is built on it; and the first line of the first message is worked out in three places, until IO-72 next changes.

Found as these were fixed: `string-trim` on a first message with a long run of blanks followed by text takes 3 s for 20,000 blanks and grows with the square, in the list, the view's name, the notice, and the choice which to resume. To be fixed. And `raw-api-request-tells-provider-cannot-be-reached` failed once in a single-process run ("the request leaves no process") and not again: to be looked at if it returns.

More for the record keeper at the close, from the work on epic 5:

8. BR-65: simple options that weaken protection and can still be asked about: ange-ftp-disable-netrc-security-check, imap-store-password, mml-secure-openpgp-always-trust, enable-remote-dir-locals, org-babel-no-eval-on-ctrl-c-ctrl-c, tramp-debug-to-file. Recommended: closed by name.
9. IO-73, description of set_variable: "Set an Emacs variable" invites requests that are refused. Recommended: "Set a simple Emacs user option: on or off, a number, or a choice from a fixed list".
10. The title of BR-65 says less than its Rule. Recommended: a new one at its next change.
