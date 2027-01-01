---
carried-out: 4c29784 5efe5ac
---

The user starts a Conversation from the list: with point on a Buffer's name it is about that Buffer, and with point on no line it is started as from the Buffer that the list was last opened from. None is about the list itself.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Read in today's code, and run in GNU Emacs 31.1, `emacs -Q --batch`, on commit 10a0b75:

- On the name of a Buffer, in an empty list, and on the empty line between two names, the command that starts a Conversation asks "User message about *Conversations*: " today, where the list was opened from a Buffer in no Project. So it does on a Project whose directory is gone.
- With point on no line, and the list opened from the view of a Conversation about a Buffer whose directory is in a Project, it starts one for that Project, and not about the Buffer.
- `emacs-as-harness-list--from` keeps a directory, and no Buffer. Emacs has nothing that tells from which Buffer a command was last run.
- `emacs-as-harness-session-id-at-point-function` cannot tell of a Buffer's name: the commands that stop a Conversation and that remove a Worktree go by it, and must find none there.
- `with-current-buffer` is enough to ask in another Buffer what a Conversation started there would be for: `emacs-as-harness--about-here`, `emacs-as-harness--project-root`, and `emacs-as-harness--about-buffer` all go by the current Buffer.
- Opening the list from a Buffer whose directory is on another machine, and moving point in it, opens no connection.
- With a first form of steps 2 to 5 tried on an export, two tests failed, and step 6 changes both. Run were the tests whose names begin with `list-`, `views-`, `raw-api-start-`, and `raw-api-resume-`.

## Steps

1. The citations first, a commit of their own, in the `.el` files here and in test/, and in QA.org: 411 lines on commit 10a0b75, none with two of the six. No title changed, every quotation stands in the successor word for word, and each case, Example, Extension, and field keeps its name and its number.

   | Record | Successor | Lines |
   |---|---|---|
   | UI-170 | UI-181 | 25 |
   | UI-171 | UI-180 | 11 |
   | UI-172 | UI-178 | 125, two of them in QA.org |
   | BR-95 | BR-101 | 7 |
   | IO-151 | IO-153 | 232 |
   | UC-106 | UC-111 | 11 |

   Match whole identifiers. `grep` for the old six finds none after it. Plans that were carried out keep theirs.

2. What a Conversation is started as from. (**IO-153: What an Extension can do with a Conversation**, Format and Each field: from; **BR-101: A folder is taken for a Project where version control keeps it**, Rule; **UI-168: The command that starts a Conversation**.)
   - The core gets the variable `emacs-as-harness-start-from-function`, beside `emacs-as-harness-session-id-at-point-function`, with a docstring that says what **IO-153** has of it.
   - One function of the core tells the place by it: which Buffer, which directory, and what Conversation. Task 2 asks it too.
     - A session_id of a Conversation about a Buffer: that Buffer, open or not.
     - A session_id of a Conversation for a Project: the directory is the root of that Project.
     - Another Buffer: the place is told in that Buffer, as if the user were there, its own function included. A Buffer that was asked already is taken itself, so that two cannot send each other round for ever.
     - Another Buffer that is closed: the directory is the current Buffer's, and there is no Buffer.
     - nil: the current Buffer, as today.
     - Anything else, a session_id of no open Conversation included, signals an error.
   - `emacs-as-harness--new-conversation` goes by the place, but not where it is given a root, as the command that has an Extension built does. Whether the directory is in a Project it asks `emacs-as-harness--project-root`, as the user starts one and not before, since that can need another machine. The questions are asked with the Buffer the user is in still the current one.

3. What starts nothing. (**UI-178: The list of Conversations**, "Two cases differ from these"; **UC-111: Ask about a Buffer**, Extensions 1f and 1g.)
   - The place is a Conversation's Project, and its directory is in no Project now: "Not in a Project: [directory] is not under version control.", with the root of that Project, also for the command that can edit. Where the directory lies in another repository, the Conversation is for that one. (**UI-180: The reply where there is no Project**, its words; **BR-101**, Rule.)
   - The Buffer is closed, and the directory is in no Project: "The Buffer the list was opened from is no longer open." For the command that can edit it is the reply of **UI-180**, with the list's directory. (**UI-179: The reply where the Buffer the list was opened from is no longer open**.)
   - Both come before the words on a model that is not set, and no transcript is made.

4. What the list answers. (**UI-178**, "The list's directory is the root of the Project" up to "started as from that buffer".)
   - On the line of a Conversation: its session_id, whether it is for a Project or about a Buffer.
   - On a name, a Project's or a Buffer's: the session_id of the newest Conversation under it, by which the name and the directory there go already.
   - On none of these, which is an empty list, or the empty line above a name: the Buffer the command was last run from.
   - One function of the list tells the row that goes with point, for this and for `emacs-as-harness-list--set-directory`, so that the two cannot differ.

5. The list keeps the Buffer the command was last run from, with the directory it had then. Run in the list itself, the command changes neither. With point on no line the list's directory is the one that Buffer has now, read with `buffer-local-toplevel-value`, and the one kept once it is closed. (**UI-178**, "the list's directory is that of the buffer the command was last run from".)

6. Tests, and no more, each seen failing first; where today's code passes a row, by breaking the line that guards it. How to write them is in docs/knowledge-base/writing-tests.org. They use `doubles-with-provider`, and start no server, program, or Git: a folder .git that is empty makes a Project, and nothing that can edit is started in one.
   - In `test/emacs-as-harness-list-test.el`, one new test: a table of where point is, with the words the first message is asked for with or the reply, and what the command that can edit says where there is no Project. The rows:
     - the empty list, opened from a Buffer in no Project;
     - a Buffer's name, with the list opened from another Buffer; the same once the Buffer of the name was closed;
     - a Project's name, with the list opened from a Buffer in no Project;
     - the empty line between two names, with the list opened from a Buffer in no Project, from one in a Project, and from the view of a Conversation about a Buffer, where that view's directory is in a Project;
     - the same line, after the command was run once more in the list itself;
     - the same line, with the Buffer the list was opened from closed: one in no Project, and one in a Project;
     - a Project's name and the line of its Conversation, with its folder .git gone, and with its directory gone;
     - the last two kinds once more with no model set: the replies stay.
   - In the same test: the rows that start nothing leave no transcript; one Conversation is started, and is under the Buffer's name; and with point on a Buffer's name, C-c C-k says "There is no Conversation here." and the running one goes on. (**UI-176: The reply once a Conversation is stopped**, case 3; **UI-177: The command that stops a Conversation**.)
   - There too, `list-asks-another-machine-nothing` goes one step on: the list is opened from a Buffer that visits a file on that machine, point is brought to no line, and an event comes. The list has that Buffer's directory, and still no connection is asked for. Nothing is started from there in this test. (**UI-178**, "asks another machine for nothing".)
   - There too, `list-keeps-point-on-an-empty-line-which-is-no-conversations` binds `default-directory` around the command that opens the list. It now opens it from a Buffer that has that directory. What it expects stays.
   - In `test/raw-api-start-test.el`, `raw-api-start-takes-a-buffer-or-a-project-by-where-it-starts` gets rows for the function set by an Extension: two Buffers that name each other, and a session_id of no open Conversation.
   - In `test/emacs-as-harness-views-test.el`, `views-use-of-the-core-what-an-extension-can` gets `emacs-as-harness-start-from-function` among what the list uses of the core, and nothing else.
   - Every other test that is there stays as it is, but for its citations.

7. QA.org, after the lines on *scratch*: two lines are added. Open the list, put point on "*scratch*" there, and start a Conversation → the message is asked for with "User message about *scratch*: ". Open the list from another Buffer outside any Project, kill that Buffer, and start one from the empty line between two names → "The Buffer the list was opened from is no longer open." (**UI-178**; **UI-179**.)

8. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

9. Try it with keys, in one throwaway Emacs of its own, in tmux with a throwaway HOME, stopped by its id, and started from a folder without Git: ask about *scratch*; open the list from it, go to its name, and start another with M-x; kill *scratch*, and start one from its name again; open the list from *Messages*, and start one from the empty line between two names; try the command that can edit on the name; take .git away from a throwaway Project that has a Conversation, and start one from its name. The view each time opens as it does from elsewhere, and the list holds the new Conversation.

## Known, and left

- Two Buffers that are shown by one name stand under one name in the list, as a closed one and another of its name whose directory is on another machine can. One started from that name is about the Buffer of the newest Conversation there. To start one about the other, point goes on the line of its Conversation. (**UI-178**, "under the Buffer they are about, as UI-174 gives it".)
- On a Project on another machine, or from such a Buffer, starting a Conversation asks that machine, as it does from any Buffer there. (**UI-178** has it of showing the list alone.)
- Resuming from the list is task 2.
