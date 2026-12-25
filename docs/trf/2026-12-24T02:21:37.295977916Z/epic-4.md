---
reviewed: false
---

# User stories

The record keeper put this epic off on 2026-12-25 until a Conversation can have a Worktree, so epic 3 comes first after all. Question 1 falls away, and BR-26 stands as it is; user story 1 is to be planned anew, on a Worktree. Question 2 is still to be asked. What follows is as it was before.

These are the user stories of UC-36: Let a model run a project's commands. Epic 4 now comes before epic 3, so no Conversation has a Worktree yet. User story 1 is all the prototype needs.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, holds for every user story here.

## Epic 3 and epic 4, now that 4 comes first

Epic 4 rests on nothing of epic 3: a command works on the Project, and what it writes there is thrown away as it ends (question 1 below). The files a model has edited come with epic 3: there a command runs in the Conversation's Worktree, and what it writes stays (user story 3). The Worktree and the merge are as epics.md has them.

## What is there already

- bubblewrap started from Emacs with no descriptor and no environment passed on, a time limit, and the ending of all it started: `emacs-as-harness--try-extension`, `--try-shell`, and `--try-arguments`, of epic 5, user story 4.
- A Tool whose work goes on while Emacs does, and ends as its Conversation is stopped: read_code, with `emacs-as-harness--follow`.
- The question in the view with its keys, the entry in the transcript, the notice, and what an Extension reads of it: epic 5, user stories 1 and 4. They are made for a change to the running Emacs, carried out at once.
- Every Tool of the effect `runs` is refused, since no Conversation has a Worktree.

## User story 1: The model runs `make check`, confined

The user asks whether the tests pass. The model runs `make check` in the Project as its files are, uncommitted changes included, while the user goes on working. The view shows `run_command make check: exit 0`, and the model says what came out. Nothing in the Project is changed. The user can stop it. This is the earliest the user can try, after its task 1.

Records, once question 1 is settled by their successors:
- UC-36: Let a model run a project's commands, all but Extension 1a
- BR-25: No command runs unconfined without the user's approval, Example 1
- BR-26: Commands run only in a Worktree, by its successor
- BR-27: A stopped command leaves nothing running, Examples 1 and 2
- BR-44: A Tool's operation ends once, and in time, a command's own limit
- UI-110: The view of one Conversation, case 2
- IO-31: What a Confined command can see
- IO-32: Arguments and results of run_command, all but unconfined
- DD-11: Tool effect, runs
- DD-15: Command settings
- ADR-11: Confine commands with bubblewrap
- UL-12: Confined command

Left to do: the binds for the Project, the settings, the result, the line. Two tasks, in epic-4-story-1.md.

## User story 2: The user lets one command run unconfined

After the prototype. The model says why a command needs the network, the user's home directory, or the Guix daemon; the user sees the whole command and the reason in the view, and runs or refuses it. Where bubblewrap does not work, every command is asked about.

Records, once questions 3 to 5 are settled:
- UC-36: Let a model run a project's commands, Extension 1a
- BR-25: No command runs unconfined without the user's approval, Examples 2 and 3
- BR-27: A stopped command leaves nothing running, Example 3
- BR-44: A Tool's operation ends once, and in time, Example 3
- UI-75: The question before a command runs unconfined
- UI-76: The notice that a Conversation asks before it changes Emacs
- UI-110: The view of one Conversation, case 2
- IO-32: Arguments and results of run_command, Each field: unconfined
- IO-61: Canonical transcript Approval encoding
- IO-72: What an Extension can do with a Conversation, Each field: asks and before
- DD-20: Conversation status, asking

Left to do: the question's words; an approved command that goes on after the answer, where an approved change is made at once; the entry without before and after; telling that bubblewrap does not work from a command that failed.

Why it can wait: until then nothing runs unconfined, and that is the safe side. Where bwrap is missing the model gets an error. Where a command failed for being confined, the model is told so (user story 1, task 2) and can give the user the line to run. Tools of a Guix manifest are there where Emacs was started inside `guix shell`, since a command gets Emacs's PATH.

## User story 3: A command runs in the Conversation's Worktree

After the prototype, with epic 3, once a Conversation has a Worktree. What a command writes there stays, and the repository can be read and not written.

Records:
- UC-36: Let a model run a project's commands, Main success scenario step 2, in a Worktree
- BR-26: Commands run only in a Worktree, Example 1
- IO-31: What a Confined command can see, Each field: worktree and repository

Why it can wait: there is no Worktree before epic 3. It is one other bind in the same arguments, tried already (confined-commands.org, "A worktree can be used, and its repository not written, inside bubblewrap").

# Questions for the record keeper

Questions 1 and 2 are needed before user story 1, task 1. Questions 3 to 5 are needed before user story 2, and can be settled with the others or later.

## 1. What may a command write to, where the Conversation has no Worktree?

BR-26: Commands run only in a Worktree, Example 2, refuses it, so without epic 3 no command would ever run.

Example: the model runs `make check`; it writes `check.log` and ten `.elc` files into the Project.

- a. The command sees the Project as it is, uncommitted and ignored files included, and can write to it, but what it writes is held in memory and gone when the command ends. Your files are never touched, `git add` and `rm -rf` among them. bubblewrap does this itself (`--overlay-src`, `--tmp-overlay`, since 0.11; yours is 0.13).
- b. The command writes to the Project itself. `check.log` and the `.elc` files are then in your Project, and so is whatever a wrong `rm` does; this goes against BR-17: User source state changes only by a change the user approved.
- c. The Project can be read only. `make check` fails where it writes anything.
- d. Worktrees first, so epic 3 before epic 4.

Recommendation: a. Tried on this Project: all 576 tests passed inside, once question 2 was answered with yes, and nothing was written outside. Its price: each command starts from your files as they are, so a build is not kept for the next command, and a model that wants to try an edit has to edit and check in one command. What a command writes counts as memory. A command does see every file of the Project, a `.env` too, as ADR-18: Keep the harness's Tools out of password files and encrypted files, Consequences, already has it.

Successors for a:
- BR-26, with Example 2 changed: without a Worktree the command works on the Project, and leaves it as it was.
- UC-36: precondition "A Conversation is open"; in the minimal guarantee, step 2, and the command of 1a, "the Worktree, or the Project where there is none".
- UL-12: "…can write only to its Conversation's Worktree, or where it has none to a copy of the Project that is gone when it ends, and to temporary files of its own…".
- IO-31: the binds of a Project without a Worktree, `--overlay-src PROJECT --tmp-overlay PROJECT`, and `--chdir` to it; bubblewrap 0.11 or later; question 2.
- IO-32: the description, "Run a shell command in the Project; what it writes there is gone once it ends, and it has no network", for a Conversation without a Worktree.

## 2. May a command also have a home directory of its own, and know the name localhost?

IO-31 gives a private, empty home, but does not tell the command where it is, and shows no `/etc/hosts`.

Example: with IO-31 as it is, 14 of this Project's 576 tests failed. With `HOME` naming an empty private directory, 8 failed. With `/etc/hosts` readable as well, none: they reach a server of their own at `localhost`. (A directory in `/tmp` that some tests take for granted was made by hand in each of the three.)

Recommendation: yes to both, in the same successor of IO-31. `/etc/hosts` shows a command, and so the model's provider, the names of other machines where you have written them there; yours has 2 lines.

## 3. What is the least change to UI-75: The question before a command runs unconfined?

Example: a command whose text holds a character that cannot be seen, asked about while a small window hides the first line of the question.

UI-116: The question before the running Emacs is changed, has the rules for both, and for a keyboard macro, but speaks of changes to the running Emacs only.

Recommendation: one successor of UI-75 with one sentence more, and one case more; UI-116 stays:
- "It comes into sight, is drawn, is scrolled to before it can be answered, and leaves point, as UI-116: The question before the running Emacs is changed gives for its question; a keyboard macro neither runs nor refuses."
- case 3: "Where a keyboard macro would run or refuse, say 'A keyboard macro cannot answer this question.'"
- It cites UI-116.

Writing the four rules out again would make two records to change each time.

## 4. What is kept and told of a command the user was asked about?

Example: you refuse `guix shell -m manifest.scm -- make check`, and look at the view, the echo area, and the transcript.

Recommendation, with a successor of each:
- UI-110, case 2: the line is `run_command [command], refused` where the user refused, and `run_command [command], not run` where the harness could not run it.
- UI-76: the notice has the command's first line in the place of the variable: `Asks: Do the tests pass? (guix shell -m manifest.scm -- make check)`.
- IO-61: an entry for a command too, with no `before` and `after`, since a command has none.
- IO-72: `asks` gives a command too, with `before` nil.

## 5. Where does an approved command run, and may it change the Project?

Example: you approve `guix shell -m manifest.scm -- make check` in a Conversation without a Worktree.

Recommendation: in the Project itself, and what it writes stays: "with everything you can reach" says so, and UC-36's minimal guarantee allows it. Say it in the successor of UC-36, at 1a1.
