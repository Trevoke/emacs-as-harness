---
reviewed: false
---

# Tasks

The model runs the Project's commands in its Conversation's Worktree, confined. The user sees each command and how it ended, and nothing outside the Worktree is changed.

What was looked at first, as ADR-15 asks:
- make-process with a filter, a sentinel, and a timer runs a command and holds nobody up, as in epic 5. `compile` and `async-shell-command` show a Buffer and give the output there; the result goes to the model, and the view has a line, so neither saves anything.
- ansi-color is not needed: the output is a pipe, and IO-32 has it "as they came".
- What a stopped command leaves need not be looked for: ending bubblewrap ends all it started.
- `git ls-files` names the repositories in a Worktree, so no folder is searched for them.

## Task 1: Run a command in the Worktree, and show how it ended

The first thing the user can try. Its plan is epic-4-story-1-task-1.md. It comes after epic-3-story-3-task-2a.md, which changes the same functions, and gets a review of its own, since it is what holds a command in.

Records: those of user story 1 in epic-4.md, but for what task 2 has.

## Task 1a: Mend what the review of task 1 found

Its plan is epic-4-story-1-task-1a.md. It comes after epic-3-story-3-task-3.md, which changes the same files. The filters a Project's Git settings name, which the harness runs unconfined on a Worktree's files, wait for the record keeper and get a task of their own.

## Task 1b: Mend what the second review found

Its plan is epic-4-story-1-task-1b.md.

## Task 1c: List files right beside a folder that cannot be opened

Its plan is epic-4-story-1-task-1c.md.

## Task 1d: Run a Project's Git filters confined

What runs a filter on a Worktree's files, for a Snapshot, a review, a merge, and a fork, runs under bubblewrap, and hooks are hidden from a command. Its plan is epic-4-story-1-task-1d.md.

Records:
- BR-78: A Project's Git filters run confined on a Worktree's files
- IO-91: What a Confined command can see, Each field: repository, hooks
- UI-125: The review of a Worktree's changes, case 12
- UC-81: Get the model's answer in a Conversation, Extension 4a
- UC-82: Merge a Worktree's changes into the project, Extension 1a
- UC-83: Fork a conversation with its files, Main success scenario step 2
- ADR-25: Confine commands with bubblewrap

For the record keeper; the task can be built without an answer, and then does as recommended:
- 60. Do the directories the user makes readable for commands count for filters too? Example: your clean filter is ~/bin/strip-notebook. It is not seen inside, so there is no Snapshot and no review. With ~/bin in `emacs-as-harness-command-readable` a command can read it, and so could the filter. DD-15: Command settings speaks of commands a model runs alone. Recommended: yes. It is the way to put right what BR-78, Example 3, refuses, and a second setting would say the same. A successor of DD-15, whose readable directories are for a Project's filters as well.

## Task 2: Say what a stopped command had written, and what confinement kept it from

Where the user stops the Conversation, the transcript gets the result "exit stopped" with what the command had written; in task 1 the call gets the error for an interrupted one, as every other Tool's does. A command that failed for being confined says so to the model. With it go two leftovers of task 1d: in a sparse checkout with filters, a fork gets only the files one without filters gets, and comments cite the records that stand since TRF-81. Its plan is epic-4-story-1-task-2.md.

Records:
- UC-36: Let a model run a project's commands, Extension 2b, what it had written
- IO-32: Arguments and results of run_command, the paragraph on the writer, and Each field: status, where the user ended it
- UC-83: Fork a conversation with its files, Main success scenario step 2

No later task is foreseen.

Known, and left:
- A Worktree has no ignored files, and a command has no network to fetch them, so a Project whose tests need `node_modules` or `config/local.el` fails there until epic 3, user story 5, is built. This Project's own Elkfile names `../e-unit.el`, which is not beside a Worktree; a link there and `emacs-as-harness-command-readable` are the user's way for now.
- A Buffer that visits a file of the Worktree keeps the old text where a command changes the file: BR-73 speaks of Tools that edit. Emacs asks before the user edits or saves over it.
- A command can fill the disk. No record bounds it.
- A tracked folder that gains HEAD, objects, and refs stays in the review and would be merged.
- A command that removes a submodule's folder, or puts a file in its place, does not show in the review; a submodule the user set up in a Worktree is named as left out; one already in the index can be both named and shown.
- `git` and `grep` are looked up by Emacs's own `exec-path`: with "." or an empty entry there, a program planted in a Worktree could be run.

Questions for the record keeper, to be asked with what the review finds:
- 54. Git settings come back into sight where another program rewrites `config` while a command runs: the rename takes the mount away. IO-91 says they are hidden.
- 55. Where bwrap is installed but cannot confine, nothing runs, and the model gets "exit 1" with bubblewrap's line, not an error as BR-77, Example 2, has it. Settled by that example; task 1a.
- 56. A readable directory that holds sockets lets a command speak to them, the Emacs server's too. None is readable unless the user says so.

Known since task 1a, and left:
- A new file of mode 000, or a tracked file made a pipe, loses the whole Snapshot.
- Where files go away while the harness looks for pipes, that one Snapshot, review, or listing gives an error.
- A repository borrowed by way of a symbolic link in `alternates` cannot be read inside.
- An error of the review stands in the echo area after the name of the function it came from, as "progn: ", by Emacs's own way of showing errors.
- A command that means harm can still hold Emacs: a repository it makes in the Worktree can name a device such as /dev/ptmx in `commondir` or `[include]`, or have a very long file of settings, and Git's listings have no time limit. For the close of the epic: a time limit on each listing, run as a process, and its words.
- Snapshots and reviews need `find`.

Known since task 1d, to be mended with what its review finds:
- What a filter says is not yet shown by `emacs-as-harness-escape-unseen`.
