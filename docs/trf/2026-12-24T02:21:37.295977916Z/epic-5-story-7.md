---
reviewed: false
---

# Tasks

The user has a model build an Extension the longer way, UC-86: Have a model build an Extension: in a Worktree, with small edits, tests, and commands of its own. It takes the place of the user stories of epic-5-extensions.md, whose 19 tasks were counted before Worktrees, commands, the review, and UC-65: Have a model write an Extension of one file were built.

## What is there

Tried on a copy of 2e97365, with a stand-in for the model: in a Git repository made by hand where IO-80 has the Extensions' Project, all of UC-86 was gone through with no new code but its question, UI-129.

| UC-86 | What meets it | What is missing |
|---|---|---|
| Step 1, a Conversation that can edit | `emacs-as-harness-start-change`, run in that Project | The Project: nothing makes it a Git repository or writes its guide (IO-80) |
| Step 2, the model writes and tries it | edit_file, write_file, and run_command with `emacs -Q --batch`; load_extension, which tries a text with the harness loaded, and asks the user nothing where it fails | A command does not see the harness, unless the user names its directory in `emacs-as-harness-command-readable` (DD-24) |
| Step 3, the review | C-c C-r shows all files as one diff; load_extension's question shows the Extension's own file against the version kept, with the functions it redefines (BR-66) | The two are not one; UI-129 is not built |
| Step 3a, a comment | C-c C-k in the review; or a refusal, and a message | |
| Step 4, load, merge, list | load_extension, from the same Conversation, tries, asks, loads, keeps the file in the Project, and lists it; C-c C-c in the review merges the rest, such as tests | The model sends the whole text once more. The kept file is not committed, so the merge says "you have uncommitted or unsaved changes in" it |
| Step 4a, an error while loading | As for one file: what can be put back is, and the version before stays | |
| Step 4b, it breaks Emacs | `emacs-as-harness-toggle-extensions`, and a restart | |

An Extension of several files is several Extensions: one can require another that is loaded (IO-78, libraries; IO-82, line).

## Task 1: Keep the user's Extensions in a Git repository

The Project that holds them is made where there is none, with its guide, and each version the user approves is a commit. The longer way then works from end to end, and every version of an Extension built the short way can be had again too. It needs no answer. Its plan is epic-5-story-7-task-1.md.

Records:
- UC-86: Have a model build an Extension, Main success scenario steps 1 and 2
- IO-80: Where the user's Extensions are kept, Each field: guide, and the paragraph on the writer
- BR-33: A form in an Extension's own language is read, not evaluated, as the guide tells the model
- ADR-8: Extend the harness with ordinary Emacs Lisp
- ADR-10: Let the harness, not a model's command, write to Git

## Task 2: Load an Extension from the Worktree

One command starts such a Conversation from anywhere; the model loads the file as it is in the Worktree, by its name alone; and its commands see the harness. It waits for questions 66 to 68, and is planned once their records stand. It was tried in some 25 lines. It ends with one run by a real model, on the test server of `docs/knowledge-base/emacs-test-tools.org`: a command of a few lines, with a test, from the request to the loaded Extension.

Records, by their successors:
- UC-86: Have a model build an Extension, Main success scenario steps 1 to 4
- IO-94: Arguments and results of the Tools that change Emacs, text
- IO-95: What a Confined command can see, readable
- UI-32: The command that starts a Conversation that can edit, with a record beside it for the new command

No later task is foreseen. With it the prototype has every step of UC-86.

# Questions for the record keeper

## 66. Where do you approve an Extension built in a Worktree?

UC-86, steps 3 and 4, and UI-129: The question before an Extension is loaded have a second way beside that of UC-65: the review of all files, with 'Load [Extension] into this Emacs? ...' over it, where C-c C-c loads and merges at once.

Example: the model wrote fork-button.el and its tests in the Worktree.

- a. The model calls load_extension with the name alone, and the harness takes the text from the Worktree. You are asked in the Conversation's view, as for an Extension of one file: the diff against the version kept, the functions it redefines, C-c C-c to load. The harness commits the file. The tests come over by the usual review and merge, if you want them.
- b. As the records stand. In the review, C-c C-c would load in this Project and merge in every other, the try would run each time the review is shown, and a review with two Extensions changed needs words of its own.

bb has an agent scaffold, build, and install a plugin with its command line, which asks y/N; no diff is shown. efrit.el evaluates what the model gives without asking.

Recommendation: a. It was tried, in some 12 lines, and there is one question to know in place of two. A successor of UC-86, whose step 3 cites UI-129: The question before an Extension of one file is loaded, and whose step 4 leaves the other files to UC-82: Merge a Worktree's changes into the project; one of IO-94, where text may be left out in a Conversation with a Worktree, and is then [name]/[name].el there, still in no more than 20000 characters; and UI-129 withdrawn. What you give up: files beside the Extension's own are not in the question. They are not loaded with it either.

## 67. With which command do you ask for an Extension?

UI-32: The command that starts a Conversation that can edit is run from a buffer of the Project.

Example: you are in notes.org and want a new command. You would first have to visit ~/.emacs.d/emacs-as-harness/extensions/, which is not there before the first Extension.

In bb you ask in any thread, and skills it brings tell the agent how to build a plugin. The notes on efrit.el tell of no such command.

Recommendation: `emacs-as-harness-build-extension`, run from anywhere. It makes the Project where there is none, and does there what `emacs-as-harness-start-change` does, the prefix argument included. In a UI record of its own. Without an answer: `emacs-as-harness-start-change` from that directory, which the first Extension of one file makes.

## 68. Do commands in the Extensions' Project see the harness?

IO-95 has a command read the system's programs, its Worktree, and what DD-24 names, by default nothing.

Example: the model writes a test for fork-button, whose file begins with (require 'emacs-as-harness). `emacs -Q --batch -l fork-button` says "Cannot open load file: No such file or directory, emacs-as-harness". load_extension loads it, but runs no test.

A bb plugin runs with full trust in its server; efrit.el evaluates in your own Emacs. Neither has this question.

Recommendation: yes, in that Project alone: a command there can read, and not write, the libraries IO-78: What the separate Emacs that tries an Extension can see names, your packages among them, and has EMACSLOADPATH for them. What a command prints goes to the model's provider, so code in those directories can. A successor of IO-95. Without an answer: you name the harness's directory in `emacs-as-harness-command-readable`, for every Project, and the model gives it with -L.

# Known, and left

- An Extension of more than 20000 characters cannot be loaded. It can be written as two, one of which requires the other.
- A graphical trial needs Xvfb on the PATH, which was not here. The guide says how to give it fonts; an Extension that draws is first seen once it is loaded.
- Where ~/.emacs.d is a Git repository of the user's, as with many, it no longer sees the Extensions' files one by one: they are in a repository of their own inside it, as IO-80 has it.
