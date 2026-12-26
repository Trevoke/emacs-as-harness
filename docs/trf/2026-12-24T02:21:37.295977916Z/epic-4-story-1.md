---
reviewed: 4af4f4f, 5d36273, 41f518e, ec34800, 70757a0; 1g not since
---

# Tasks

The model runs the Project's commands in its Conversation's Worktree, confined. The user sees each command and how it ended, and nothing outside the Worktree is changed.

What was looked at first, as ADR-15 asks:
- make-process with a filter, a sentinel, and a timer runs a command and holds nobody up, as in epic 5. `compile` and `async-shell-command` show a Buffer and give the output there; the result goes to the model, and the view has a line, so neither saves anything.
- ansi-color is not needed: the output is a pipe, and IO-104 has it "as they came".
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
- BR-80: A Project's Git filters run confined on a Worktree's files
- IO-95: What a Confined command can see, Each field: repository, hooks
- UI-142: The review of a Worktree's changes, case 12
- UC-96: Get the model's answer in a Conversation, Extension 4a
- UC-93: Merge a Worktree's changes into the project, Extension 1a
- UC-97: Fork a conversation with its files, Main success scenario step 2
- ADR-26: Confine commands with bubblewrap

For the record keeper; the task can be built without an answer, and then does as recommended:
- 60. Do the directories the user makes readable for commands count for filters too? Example: your clean filter is ~/bin/strip-notebook. It is not seen inside, so there is no Snapshot and no review. With ~/bin in `emacs-as-harness-command-readable` a command can read it, and so could the filter. DD-24: Command settings speaks of commands a model runs alone. Recommended: yes. It is the way to put right what BR-80, Example 3, refuses, and a second setting would say the same. A successor of DD-24, whose readable directories are for a Project's filters as well.

## Task 1f: Mend what the review of the filters' mends found

Its plan is epic-4-story-1-task-1f.md. It comes before the user tries a Project with filters.

## Task 1g: Let C-g end a check, and hold no answer up for one

Its plan is epic-4-story-1-task-1g.md.

## Task 2: Say what a stopped command had written, and what confinement kept it from

Where the user stops the Conversation, the transcript gets the result "exit stopped" with what the command had written; in task 1 the call gets the error for an interrupted one, as every other Tool's does. A command that failed for being confined says so to the model. With it go two leftovers of task 1d: in a sparse checkout with filters, a fork gets only the files one without filters gets, and comments cite the records that stand since TRF-81. Its plan is epic-4-story-1-task-2.md.

Records:
- UC-36: Let a model run a project's commands, Extension 2b, what it had written
- IO-104: Arguments and results of run_command, the paragraph on the writer, and Each field: status, where the user ended it
- UC-97: Fork a conversation with its files, Main success scenario step 2

## Task 1e: Mend what the review of confined filters found

It is built after task 2. No call of Git outside bubblewrap runs a filter in a Worktree, what a confined script leaves is checked, and bringing it over does not hold Emacs. Its plan is epic-4-story-1-task-1e.md.

Records:
- BR-80: A Project's Git filters run confined on a Worktree's files, Rule
- BR-18: Saving a Snapshot changes nothing the user has, Rule
- UC-96: Get the model's answer in a Conversation, Extension 4a
- UC-93: Merge a Worktree's changes into the project, Main success scenario step 1
- UC-97: Fork a conversation with its files, Main success scenario step 2
- UI-142: The review of a Worktree's changes, case 12

For the record keeper; steps 8 to 10 of the plan wait for the answers:
- 61. What where a filter gives other text confined, and does not fail? Example: your clean filter puts @HOME@ for your home directory. Confined, HOME is another, so the path itself goes into the Snapshot, and into the Project's commit at a merge. BR-80 speaks only of a filter that cannot run and one that fails. Recommended: when a Worktree is made, compare what the filters give confined with the commit; where it differs, no Snapshots, and 'Cannot review: [reason].'
- 62. May a filter change git-lfs's store? Example: the model changes a filter so that it overwrites .git/lfs/objects; the only copy of a picture you have not pushed is gone. BR-80 lets these steps write the store. Recommended: a filter can only add to it, and only a file whose SHA-256 is its name.
- 63. Does opening a file of a Worktree in Emacs run its filters? Example: the model changed the filter's script, and you press RET in the review to look at the file; Emacs asks for git status, which runs the script unconfined, before you merge. BR-80 names the harness's own steps only. Recommended: no; Emacs asks Git with the filters off for those files.

No later task is foreseen.

Known, and left:
- A Worktree has no ignored files, and a command has no network to fetch them, so a Project whose tests need `node_modules` or `config/local.el` fails there until epic 3, user story 5, is built. This Project's own Elkfile names `../e-unit.el`, which is not beside a Worktree; a link there and `emacs-as-harness-command-readable` are the user's way for now.
- A Buffer that visits a file of the Worktree keeps the old text where a command changes the file: BR-73 speaks of Tools that edit. Emacs asks before the user edits or saves over it.
- A command can fill the disk. No record bounds it.
- A tracked folder that gains HEAD, objects, and refs stays in the review and would be merged.
- A command that removes a submodule's folder, or puts a file in its place, does not show in the review; a submodule the user set up in a Worktree is named as left out; one already in the index can be both named and shown.
- `git` and `grep` are looked up by Emacs's own `exec-path`: with "." or an empty entry there, a program planted in a Worktree could be run.

Questions for the record keeper, to be asked with what the review finds:
- 54. Git settings come back into sight where another program rewrites `config` while a command runs: the rename takes the mount away. IO-95 says they are hidden.
- 55. Where bwrap is installed but cannot confine, nothing runs, and the model gets "exit 1" with bubblewrap's line, not an error as BR-77, Example 2, has it. Settled by that example; task 1a.
- 56. A readable directory that holds sockets lets a command speak to them, the Emacs server's too. None is readable unless the user says so.

Known since task 1a, and left:
- A new file of mode 000, or a tracked file made a pipe, loses the whole Snapshot.
- Where files go away while the harness looks for pipes, that one Snapshot, review, or listing gives an error.
- A repository borrowed by way of a symbolic link in `alternates` cannot be read inside.
- An error of the review stands in the echo area after the name of the function it came from, as "progn: ", by Emacs's own way of showing errors.
- A command that means harm can still hold Emacs: a repository it makes in the Worktree can name a device such as /dev/ptmx in `commondir` or `[include]`, or have a very long file of settings, and Git's listings have no time limit. For the close of the epic: a time limit on each listing, run as a process, and its words.
- Snapshots and reviews need `find`.

Known since task 1d and its review:
- A fork's index does not say when its filtered files were written, so its Snapshots and reviews clean them all each time, and a fork of a very large Project with filters gets none.

Known since task 1e, and left:
- In a Project with filters, a fork takes 14 s more with 3,000 filtered files of one process each, 0.1 s with a few. Emacs waits meanwhile; C-g gives the fork up.
- Where Emacs is killed during that check, a Worktree named [session_id]-check can stay in the Worktree root.
