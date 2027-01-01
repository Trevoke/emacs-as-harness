---
carried-out: 81170f2
---

The user resumes a Conversation about a Buffer by that Buffer's name, finds those about the Buffer they are in first, and is asked which to resume also where the machine their Buffer is on cannot be reached. This task is built after task 1.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Read in today's code, and run in GNU Emacs 31.1, `emacs -Q --batch`, on commit 10a0b75:

- A transcript with BUFFER in place of PROJECT is offered as "unreadable" today, without the Buffer. Where a message in it has a line that begins with "#+PROJECT: " among its first 4096 characters, that line is taken for its Project.
- From a Buffer whose machine cannot be reached, the command ends in a connection error, and asks nothing: `emacs-as-harness--project-root` looks at the directory.
- `emacs-as-harness--read-header` reads BUFFER and FILE; `emacs-as-harness--about-now` and `emacs-as-harness--about-shown` tell the open Buffer and the name shown, and ask no other machine.
- `file-in-directory-p` follows links, and so asks. `string-prefix-p`, on a root that ends in a slash, goes by the path alone.
- Tramp, by a shell on this machine: a Buffer that visits a file under the remote home directory has the whole path as its directory, as transcripts do. `vc-call-backend` gives the root with "~", and the view of a Conversation started there has that as its directory. By the path alone that view would be in no Project, so step 2 takes what its Conversation's transcript names.
- With a first form of tasks 1 and 2 tried on an export, no test that is there failed for task 2, and from a Buffer on a machine that cannot be reached the question came and a Conversation was opened with no connection asked for. Run were the tests whose names begin with `list-`, `views-`, `raw-api-start-`, and `raw-api-resume-`.

## Steps

1. What is read of each transcript, by `emacs-as-harness--offer`. (**UI-181: The words that ask which Conversation to resume**, its words; **IO-147: Canonical Org transcript encoding**, Format and Each section: PROJECT, BUFFER, and FILE.)
   - The Project, or the Buffer's name and file, from the lines above "* Messages" alone: the first of PROJECT and BUFFER there, and FILE where it is on the line after BUFFER.
   - A BUFFER or FILE that is out of its form is a Buffer that cannot be read: the Conversation is given among the others, as 'unreadable', without either, as for a Project today.
   - One about a Buffer that has no message is not offered, since it has no Worktree. One whose first message alone cannot be read keeps its Buffer.
   - Each file is still read once, and whose it is, is told after all are read: step 2 needs all the roots.

2. Where the user is. (**UC-109: Resume a conversation**, Main success scenario step 1 and Extension 1a; **BR-101: A folder is taken for a Project where version control keeps it**, Rule; **UI-181**, "Asking this asks another machine for nothing".) The place is told by the function of task 1, step 2, so that the list and a view are seen as by the command that starts one. In this order:
   - The place is a Conversation about a Buffer, as in its view: that Buffer, open or not, and no Project, whatever the directory.
   - It is a Conversation for a Project, by its line or its Project's name in the list: that Project, also where its directory is gone.
   - It is the view of a Conversation for a Project on another machine: that Project, by the root its transcript names, which `emacs-as-harness-conversation` gives as :root.
   - The directory is on another machine: the deepest root, of those the transcripts name and those of the Conversations open in the running Emacs, that the directory begins with, each root ending in a slash; where there is none, no Project, and the Buffer the user is in.
   - Otherwise `emacs-as-harness--project-root`, as today; where that gives none, the Buffer the user is in.
   - Where the Buffer the list was opened from is closed, there is none the user is in: its directory alone counts, by the last two.
   `emacs-as-harness--project-here` goes: this stands in its place.

3. Which come first. (**UI-181**, "Those of the".)
   - In a Project, those of it, told by `emacs-as-harness--names-project-p` as today.
   - In none, those about the Buffer the user is in: where either has a file, those with the same file, and else those with the same name. Neither path is looked at. A name or a path read with U+FFFD in it is none the user is in. (**BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule.)
   - Of either, the one changed last first, as today.

4. What is said of each. (**UI-181**, its words, cases 2 and 3, and its last two Examples; **UI-174: The name shown of a Buffer a Conversation is about**; **UC-109**, Extension 1g.)
   - Those that come first have neither Project nor Buffer after the message.
   - Of the others, one about a Buffer has the name shown where a Project's stands, and ", not open" after it where `emacs-as-harness--about-now` finds no open Buffer. Where it finds one, the name is the one that Buffer has now.
   - Each name and file is looked up once for one question, as `emacs-as-harness--project-words` does with a root: the lookup can ask version control on this machine.

5. What follows the choice stays as it is: such a Conversation is opened with the name and the file its transcript has. (**UC-109**, Main success scenario step 2.) The docstring of the command, which has "of any Project", says that it may be about any Buffer. (**UI-158: The command that resumes a Conversation**.)

6. Tests, and no more, each seen failing first; where today's code passes a row, by breaking the line that guards it. How to write them is in docs/knowledge-base/writing-tests.org. They use `start-test--call-with-sessions` and the functions beside it, in `test/raw-api-start-test.el`, and start no server, program, or Git.
   - One new test, a table of where the user is, with all that is offered from there. The transcripts: two about *eah-mail*, one about a file, one about a Buffer that is not open, one for a Project, one with "#+PROJECT: " at the start of a line of its first message, one about a Buffer without a message, one with a BUFFER that is no JSON string, and one with a FILE that is not absolute. The user is in: the Buffer *eah-mail*, in no Project; the Buffer of the file; the Project; a Buffer in no Project that none is about; the view of a Conversation about *eah-mail*, where the view's directory is in the Project, and the same with *eah-mail* closed.
   - One new test for a Buffer on another machine, with a handler made for the test that counts what looks at a file, and signals an error for it. Transcripts for a root there, for a root below it, and for one whose name only begins alike. The user is in a directory below the deepest; in one below the outer alone; in none of them, in a Buffer that a Conversation is about; and in the view of a Conversation whose :root is whole and whose kept root has "~". The question comes each time, the first choice is opened, and nothing was counted.
   - In `test/emacs-as-harness-list-test.el`, one new test: from the list with point on a Buffer's name, those about that Buffer come first; on the name of a Project whose directory is gone, that Project's; and on no line, those of the Buffer the list was opened from.
   - `raw-api-resume-offers-the-transcripts-it-cannot-read`, `raw-api-resume-asks-a-conversations-machine-nothing-to-order-them`, and every other test that is there keep what they expect. One that calls a function whose arguments change is brought to the new ones.

7. QA.org, after the line on resuming that begins "Close the try-out copy": two lines are added. Start the copy again, and from *scratch* outside any Project resume → the Conversations about *scratch* come first, without its name; from a file of a Project they are among the others, as "[first message] (*scratch*, [time], [session_id])". Resume one about a Buffer that is not open → ", not open" stands after its name, and it opens all the same. (**UI-181**; **UC-109**, Extension 1g.)

8. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

9. Try it with keys, in one throwaway Emacs of its own, in tmux with a throwaway HOME, stopped by its id, and started from a folder without Git: ask about *scratch* and about a file there; quit, start Emacs again, and resume from *scratch*, from the file, and from a throwaway Project, by typing the Buffer's name; resume the one about the file before it is opened; and run the command in a Buffer whose directory is on a made-up host under .invalid, where the question must come at once.

## Known, and left

- An open Buffer without a file whose directory is on another machine is given as ", not open" where the user is elsewhere: whether it is in a Project cannot be told without asking that machine, so it is not known again. From that Buffer itself, its Conversations come first. (**BR-100**, Rule; **UI-181**.)
- A Project on another machine that the user reached by a link, or by another way of naming the host, is not taken for the one a transcript names: its Conversations are among the others. (**UI-181**, "by its path alone".)
