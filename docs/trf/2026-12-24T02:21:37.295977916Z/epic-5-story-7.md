---
reviewed: 779d065, 95b7b77, 68d6090, c7fc900, ebfb884, 467882e, 3225594
---

# Tasks

The user has a model build an Extension the longer way, UC-89: Have a model build an Extension: in a Worktree, with small edits, tests, and commands of its own. It takes the place of the user stories of epic-5-extensions.md, whose 19 tasks were counted before Worktrees, commands, the review, and UC-98: Have a model write an Extension of one file were built.

## What is there

Tried on a copy of 2e97365, with a stand-in for the model: in a Git repository made by hand where IO-97 has the Extensions' Project, all of UC-38, as it then stood, was gone through with no new code but its question over the review, which TRF-84 has since taken away. The table is of that trial.

| UC-89 | What meets it | What is missing |
|---|---|---|
| Step 1, a Conversation that can edit | `emacs-as-harness-start-change`, run in that Project | The Project: nothing makes it a Git repository or writes its guide (IO-97) |
| Step 2, the model writes and tries it | edit_file, write_file, and run_command with `emacs -Q --batch`; load_extension, which tries a text with the harness loaded, and asks the user nothing where it fails | A command does not see the harness, unless the user names its directory in `emacs-as-harness-command-readable` (DD-24) |
| Step 3, the question | load_extension's question shows the Extension's own file against the version kept, with the functions it redefines (BR-66); C-c C-r shows all files as one diff | The name alone in place of the text (IO-108) |
| Step 3a, a refusal | C-c C-k on the question, and a message | |
| Step 4, load, commit, list | load_extension, from the same Conversation, tries, asks, loads, keeps the file in the Project, and lists it; C-c C-c in the review merges the tests | The kept file is not committed, so the merge says "you have uncommitted or unsaved changes in" it |
| Step 4a, an error while loading | As for one file: what can be put back is, and the version before stays | |
| Step 4b, it breaks Emacs | `emacs-as-harness-toggle-extensions`, and a restart | |

An Extension of several files is several Extensions: one can require another that is loaded (IO-96, libraries; IO-98, line).

## Task 1: Keep the user's Extensions in a Git repository

The Project that holds them is made where there is none, with its guide, and each version the user approves is a commit. The longer way then works from end to end, and every version of an Extension built the short way can be had again too. Its plan is epic-5-story-7-task-1.md.

Records:
- UC-89: Have a model build an Extension, Main success scenario steps 1 and 2
- IO-97: Where the user's Extensions are kept, Each field: guide, and the paragraph on the writer
- BR-33: A form in an Extension's own language is read, not evaluated, as the guide tells the model
- ADR-8: Extend the harness with ordinary Emacs Lisp
- ADR-10: Let the harness, not a model's command, write to Git

## Task 2: Load an Extension from the Worktree

One command starts such a Conversation from anywhere; the model has the Extension loaded by its name alone, as it is in the Worktree; and its commands see the harness. It ends with one run by a real model. Its plan is epic-5-story-7-task-2.md.

Records:
- UC-89: Have a model build an Extension, Main success scenario steps 1 to 4
- UI-128: The command that has an Extension built
- UI-135: The question before an Extension of one file is loaded, "or by its name alone"
- IO-108: Arguments and results of the Tools that change Emacs, Each field: description and text
- IO-95: What a Confined command can see, Each field: readable and variables
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs

With it the prototype has every step of UC-89.

## Task 3: Load at a start only what the user approved

What the review of tasks 1 and 2 found. A merge can write the file of a listed Extension, and the next start loaded it, though the user was never asked. The harness keeps the text the user last approved, and compares. Its plan is epic-5-story-7-task-3.md.

Records, some of which get successors:
- UC-89: Have a model build an Extension, Main success scenario steps 1 to 4, and Minimal guarantee
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere
- IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
- IO-97: Where the user's Extensions are kept, Format, Each field: guide, and the paragraph on the writer
- IO-98: Which Extensions are loaded when Emacs starts, Each field: line
- IO-108: Arguments and results of the Tools that change Emacs, Each field: text, version, and error
- IO-95: What a Confined command can see, Format and Each field: readable
- UI-134: The reply once an Extension is loaded, or not
- UI-135: The question before an Extension of one file is loaded, case 1

# Questions for the record keeper

Settled, in TRF-84, as recommended:
- 66, where an Extension built in a Worktree is approved: in the Conversation's view, by the question for an Extension of one file (UC-89, UI-135, IO-108).
- 67, the command: `emacs-as-harness-build-extension` (UI-128).
- 68, what commands in the Extensions' Project see: the harness and the user's libraries (IO-95, ADR-26).

Agreed after the review of tasks 1 and 2, TRF-87: a start loads only the text the user last approved; the question is against that text; a commit that fails is told; commands never see the harness's kept directory.

Open: 82, how the user has their own edit of an Extension loaded without a model. Proposed in epic-5-story-7-task-3.md, step 9: a command that shows the question's words and asks.

# Known, and left

- An Extension of more than 20000 characters cannot be loaded. It can be written as two, one of which requires the other.
- A graphical trial needs Xvfb on the PATH, which was not here. The guide says how to give it fonts; an Extension that draws is first seen once it is loaded.
- Where ~/.emacs.d is a Git repository of the user's, as with many, it no longer sees the Extensions' files one by one: they are in a repository of their own inside it, as IO-97 has it.

Known since task 1, and left:
- An Extension's folder that is a Git repository of its own is not committed, and nothing says so. Where the user's own Git ignore file names it, it is not committed either, and since task 3 the reply says so.
- C-g during the commit after loading leaves the Extension loaded and listed, and the model without a result.
- More is in epic-5-story-7-task-3.md, "Known, and left".

Known since task 3:
- The mends of the review are in epic-5-story-7-task-4.md.
- A load that names a kept file by its whole path is held to the approval at a start and during an approved load; later it is not. The guide of an Extensions' Project that is there already is not brought up to date.
- One run of the tests lost a group without an error; the cause is not found. Five full runs since have passed.
- The error for a text without the lexical-binding line is in epic-1-story-4-task-8.md (TRF-90).

## Task 7: Name no function as redefined that was only called first

Its plan is epic-5-story-7-task-7.md.
