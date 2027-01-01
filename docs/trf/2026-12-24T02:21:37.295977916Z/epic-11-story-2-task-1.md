---
carried-out: false
---

The user starts a Conversation from the list: with point on a Buffer's name it is about that Buffer, and with point on no line it is started as from the Buffer that the list was last opened from.

Not to be built before the record keeper has answered how the list tells the core what a Conversation is started as from: **IO-151: What an Extension can do with a Conversation** has nothing for it, and the list uses only what an Extension can. (**ADR-16: Build the harness's own features as Extensions**, Decision.) Steps 1 and 2 are written for a fourth variable there; its name, and its record, come with the answer.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Read in today's code, and run in GNU Emacs 31.1, `emacs -Q --batch`, on commit 4f70010:

- On the name of a Buffer, in an empty list, and on the empty line between two names, the command that starts a Conversation asks "User message about *Conversations*: " today, where the list was opened from a Buffer in no Project. On the line of a Conversation about a Buffer, and on the name of a Project, it does what it should.
- With point on no line, and the list opened from the view of a Conversation about a Buffer that is in a Project by now, it starts one for that Project, and not about the Buffer.
- `emacs-as-harness-list--from` keeps a directory, and no Buffer. Emacs has nothing that tells from which Buffer a command was last run.
- `emacs-as-harness-session-id-at-point-function` cannot tell of a Buffer's name: the commands that stop a Conversation and that remove a Worktree go by it, and must find none there.
- `with-current-buffer` is enough to ask in another Buffer what a Conversation started there would be for: `emacs-as-harness--about-here`, `emacs-as-harness--project-root`, and `emacs-as-harness--about-buffer` all go by the current Buffer.
- Opening the list from a Buffer whose directory is on another machine, and moving point in it, opened no connection, today and with the steps below.
- With a first form of steps 1 to 4 tried on an export, two tests failed, and step 5 changes both. Run were the tests whose names begin with `list-`, `views-`, `raw-api-start-`, `raw-api-resume-`, and `emacs-as-harness-`, and no others.

## Steps

1. Where a Conversation is started from. (**UI-172: The list of Conversations**, "The list's directory is the root of the Project" up to "started as from that buffer"; **UI-168: The command that starts a Conversation**; **BR-95: A folder is taken for a Project where version control keeps it**, Rule.)
   - The core gets one more variable for an Extension to set, beside `emacs-as-harness-session-id-at-point-function`, local to each Buffer and nil by default: a function of no arguments that gives what a Conversation started in that Buffer is started as from. It gives a session_id, for the same Buffer as that Conversation is about; or another Buffer; or nil, for the current Buffer itself.
   - `emacs-as-harness--new-conversation` asks it first, but not where it is given a root, as the command that has an Extension built does. What it then reads of a Buffer, which is the Conversation it shows, its Project, itself, and its directory for the reply, it reads in that Buffer. The questions are asked, and the Conversation is started, with the Buffer the user is in still the current one.
   - The Buffer the list was opened from is asked as the user starts one, and not before: whether it is in a Project can need the other machine its directory is on.

2. What the list answers. (**UI-172**, the same sentence.)
   - On the line of a Conversation about a Buffer: that Conversation. On the name of a Buffer: the newest one under it, by which the directory there goes already. Whether the Buffer is open does not count. (**BR-95**, Example 4; **BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule.)
   - On the name of a Project, or on the line of a Conversation for one: nil. The list's directory is that Project's root, as today.
   - On none of these, which is an empty list, or the empty line above a name: the Buffer the command was last run from. Where that one shows a Conversation about a Buffer, as its view does, step 1 finds the same Buffer there.
   - One function of the list tells the row that goes with point, for this and for `emacs-as-harness-list--set-directory`, so that the two cannot differ.

3. The list keeps the Buffer the command was last run from, with the directory it had then. Run in the list itself, the command changes neither. With point on no line the list's directory is the one that Buffer has now, read with `buffer-local-toplevel-value`, and the one kept once it is closed. (**UI-172**, "the list's directory is that of the buffer the command was last run from".)

4. The command that starts one that can edit goes by the same. On the name of a Buffer it says 'Not in a Project: this Conversation is about [Buffer].'; on no line, what it would say in the Buffer the list was last opened from, with that one's directory. (**UI-171: The reply where there is no Project**, its words and case 1.) No words are new.

5. Tests, and no more, each seen failing first; where today's code passes a row, by breaking the line that guards it. How to write them is in docs/knowledge-base/writing-tests.org. They use `doubles-with-provider`, and start no server, program, or Git: a folder .git that is empty makes a Project, and nothing that can edit is started in one.
   - In `test/emacs-as-harness-list-test.el`, one new test: a table of where point is, with the words the first message is asked for with, and what the command that can edit says where there is no Project. The rows:
     - the empty list, opened from a Buffer in no Project;
     - a Buffer's name, with the list opened from another Buffer; the same once the Buffer of the name was closed;
     - a Project's name, with the list opened from a Buffer in no Project;
     - the empty line between two names, with the list opened from a Buffer in no Project, from one in a Project, and from the view of a Conversation about a Buffer, where that view's directory is in a Project;
     - the same line, after the command was run once more in the list itself.
   - In the same test: one of the Conversations is started, and is under the Buffer's name; and with point on a Buffer's name, C-c C-k says "There is no Conversation here." and the running one goes on. (**UI-176: The reply once a Conversation is stopped**, case 3; **UI-177: The command that stops a Conversation**.)
   - There too, `list-asks-another-machine-nothing` goes one step on: the list is opened from a Buffer that visits a file on that machine, point is brought to no line, and an event comes. The list has that Buffer's directory, and still no connection is asked for. Nothing is started from there in this test.
   - There too, `list-keeps-point-on-an-empty-line-which-is-no-conversations` binds `default-directory` around the command that opens the list. It now opens it from a Buffer that has that directory. What it expects stays.
   - In `test/emacs-as-harness-views-test.el`, `views-use-of-the-core-what-an-extension-can` gets the variable of step 1 among what the list uses of the core, and nothing else.
   - Every other test that is there stays as it is, and keeps what it expects.

6. QA.org, after the lines on *scratch*: one line is added. Open the list, put point on "*scratch*" there, and start a Conversation → the message is asked for with "User message about *scratch*: "; do it again from the empty line between two names, with the list opened from another Buffer outside any Project → that Buffer is named. (**UI-172**, its words.)

7. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

8. Try it with keys, in one throwaway Emacs of its own, in tmux with a throwaway HOME, stopped by its id, and started from a folder without Git: ask about *scratch*; open the list from it, go to its name, and start another with M-x; kill *scratch*, and start one from its name again; open the list from *Messages*, and start one from the empty line between two names; try the command that can edit on the name. The view each time opens as it does from elsewhere, and the list holds the new Conversation.

## Two cases that wait for an answer too

They keep what they do today until they are answered, and no test is written for them:

- Point is on no line, and the Buffer the list was last opened from is closed by now: the list answers nil, and its directory decides. Where that is in no Project, the Conversation is about the list.
- Point is on the name of a Project, or on the line of a Conversation for one, and its directory is gone, or under no version control any more: the Conversation is about the list.

## Known, and left

- Two Buffers that are shown by one name stand under one name in the list, as a closed one and another of its name whose directory is on another machine can. One started from that name is about the Buffer of the newest Conversation there. To start one about the other, point goes on the line of its Conversation. (**UI-172**, "under the Buffer they are about, as UI-174 gives it".)
- Resuming from the list is the next task, with the question which Conversation to resume.
