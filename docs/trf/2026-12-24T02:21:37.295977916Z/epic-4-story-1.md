---
reviewed: false
---

# Tasks

The model runs the Project's commands, confined. The user sees each command and how it ended, and nothing of theirs is changed.

What was looked at first, as ADR-15 asks:
- make-process with a filter, a sentinel, and a timer runs a command and holds nobody up, as in epic 5. `compile` and `async-shell-command` show a Buffer and give the output there; the result goes to the model, and the view has a line, so neither saves anything.
- ansi-color is not needed: the output is a pipe, and IO-32 has it "as they came".
- What a stopped command leaves need not be looked for: ending bubblewrap ends all it started.
- An overlay of bubblewrap's own keeps the Project as it was. It is in confined-commands.org, "A command can write to the Project and change nothing in it".

## Task 1: Run a command on the Project, and show how it ended

The first thing the user can try. Its plan is epic-4-story-1-task-1.md.

Records: those of user story 1 in epic-4.md, but for what task 2 has.

## Task 2: Say what a stopped command had written, and what confinement kept it from

Where the user stops the Conversation, the transcript gets the result "exit stopped" with what the command had written; in task 1 the call gets the error for an interrupted one, as every other Tool's does. A command that failed for being confined says so to the model. In a Project that is itself a linked worktree of Git, git status and git log work.

Records:
- UC-36: Let a model run a project's commands, Extension 2b, what it had written
- IO-32: Arguments and results of run_command, the paragraph on the writer, and Each field: status, where the user ended it
- IO-31: What a Confined command can see, Each field: repository

No later task is foreseen.
