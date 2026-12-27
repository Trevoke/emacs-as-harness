---
reviewed: false
---

# Tasks

In order. The approval comes first, as the user wants it first for their QA. Only task 1 has its plan; each other gets one once the task before it is carried out. The user story is reviewed once, after task 6.

## Task 1: Each press of C-c C-c does one step

The citations of the superseded records are moved, by a script. Then the question's new words, its last line that says the next step, C-c C-c from anywhere in the view, without a wait, and a question that leaves point where it is. Its plan is epic-6-story-1-task-1.md. Size: the code gets some 20 lines shorter; more is changed in the tests.

Records:
- UI-152: The question before the running Emacs is changed
- UI-149: The question before an Extension of one file is loaded

## Task 2: Blocks

Names, bars, and colours for the user, the assistant, the question, and the field; the field's label, with its two wordings. Size: medium, about 80 lines.

To settle by a trial before it is planned:
- In a window with a display table of its own, which the harness gives one that shows a question, Emacs left out the `line-prefix` of the line at the start of which point was. The bar of the question's first line may so be missing as point goes there.
- `paragraph-start` of the view knows the label by "Message$", and the label gets more words.
- The label changes while there is a draft under it, and the draft, point, and undo stay.

Records:
- UI-147: The view of one Conversation, the paragraphs on blocks, names, and the field's label
- SG-1: Colours of the view of a Conversation, the blocks

## Task 3: Folding

The lines of Tool requests between two messages fold into one once the answer is there; TAB opens and closes it, and a search opens it. The core tells the view which lines say that a request was refused or failed. Size: medium to large, about 120 lines; the four kinds of line that stay are most of it.

Records:
- UI-147: The view of one Conversation, the paragraph on folding, and cases 8 and 9
- IO-112: What an Extension can do with a Conversation, Each field: not-done

## Task 4: The status line

The moving sign, the time since the user sent the message, and, while asking, the next step in the words of the question's last line, from the function of task 1, set where that line is. One timer for each view that is shown and runs, and none otherwise. Size: small to medium, about 60 lines.

Records:
- UI-147: The view of one Conversation, cases 5 and 7
- SG-1: Colours of the view of a Conversation, the status

## Task 5: How much context is taken up

The size at the end of the status line. It has a task of its own since it sends a request the harness did not send before: when it may go out, and to where, is to be read in review apart from the looks. Size: medium, about 80 lines, with rows in the tests that have a server of their own.

Records:
- UC-100: Get the model's answer in a Conversation, Main success scenario step 1
- IO-110: OpenAI-style raw API list of models
- IO-111: OpenAI-style raw API interaction messages, Each field: total_tokens
- IO-112: What an Extension can do with a Conversation, Each field: context-used and context-total
- UI-147: The view of one Conversation, case 6

## Task 6: The words elsewhere

What QA.org and the pages still say of the view as it was. Size: small, words only. The user has edits of their own in QA.org: it waits until they are committed or the user says so, and changes only the items named here, not the user's marks or feedback.

- `QA.org`: the item with "Change this Emacs? fill-column…" on one line; the item on pressing C-c C-c the moment a question comes, with "Read the question first." and the second it waits, and "I want this sooner: M-x on a question…", as neither the words nor the wait are there any more; the item on "Answer the question first.", which now also goes to the question; "Load insert-date into this Emacs? It can do anything…" on one line, and what is said there of a long one, as one press now goes to the question first. The items on the field "under "Message"", on the status "running", and on the line for each thing the model looks at, which now folds. New items for what tasks 1 to 5 add. The `:RECORDS:` lines that name UI-116, UI-135, or UI-141.
- `site/index.html`: the two questions quoted in full, one for an Extension and one for `fill-column`, and the sentence that C-c C-c loads only after the question has stood for a second.
- `site-src/extend/` and the page made of it, `site/extend/index.html`: its texts are the output of a trial at a pinned revision, and `scene.mjs` takes the question's last line off by its words. `site-src/extend/trial/trial.el` takes the old last line off the question too, which no longer has one: that goes. The page also says that C-c C-c waits until the question has stood for a second. Run the trial anew at the revision of task 5 and build the page from it; do not edit the texts by hand, and leave the citations in its evidence, which are of that trial.
- `README.md` and `extensions-guide.md` say nothing of this that becomes untrue; look again once tasks 2 to 5 are done.

Records:
- UI-147: The view of one Conversation
- UI-152: The question before the running Emacs is changed
- UI-149: The question before an Extension of one file is loaded

## Looked at, and nothing to do

The user could not try UI-140's question which Conversation to stop where several run. `raw-api-start-asks-which-conversation-to-stop`, in `test/raw-api-start-test.el`, covers it: with one running, one waiting, and one asking, it asks "Stop which Conversation? " over the two, newest first, and stops the chosen one alone; an empty answer or C-g stops none; nor is one stopped that ended meanwhile.
