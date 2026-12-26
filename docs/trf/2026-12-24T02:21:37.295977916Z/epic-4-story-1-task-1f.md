---
carried-out: false
---

Mends from the second review of confined filters, of ec34800. The tests follow `docs/knowledge-base/writing-tests.org`.

1. A check that did not come to an end counts as not passed. Where the filters cannot run as a Worktree or a fork is made, mark it as not checked; its answers have no Snapshot and its review and merge are refused, also once the filter is mended, with a reason that says to make a new Worktree: "the Project's filters could not be checked as this Worktree was made: [Git's words]; mend them and start a new Conversation". Tried by the reviewer: a filter in a directory made readable afterwards ran unchecked, and the user's home directory got into the Project's commit. A Project without a commit, or without a filtered file in it, has nothing to check and is not marked. (**BR-80: A Project's Git filters run confined on a Worktree's files**, Rule and Examples 3 and 6; **UI-125: The review of a Worktree's changes**, case 12.)

2. In `emacs-as-harness--bring-script`, refuse where `lfs`, `lfs/objects`, or a folder below them on the way to a file is a link, by what `emacs-as-harness--left-by` does if it serves. A model's filter had another store's file brought into the Project so. (**BR-80**, Rule, "files they add"; **DD-24: Command settings**.)

3. In `emacs-as-harness--check-filters`, give the user's own cleaning `GIT_WORK_TREE` for the new Worktree too, as for a fork, so that a filter without a smudge that adds a line raises no false alarm. (**BR-80**, Rule, "give the same confined".)

4. In `emacs-as-harness--blocked-words`, "could not resolve host" in place of "could not resolve", and nothing for "unable to resolve", so that a missing import is not told as confinement. See first that git, curl, and npm's EAI_AGAIN and ENOTFOUND are still found. (**IO-32: Arguments and results of run_command**, the paragraph on the writer.)

5. Tests, seen to fail first: a filter that cannot run at first and can later, for a new Worktree and a fork; a link at `lfs/objects`; a filter that adds a line; the words of step 4 as rows; `core.autocrlf` passed inside.

Known, and left:
- With the user's own `lfs.storage` a new git-lfs file cannot be merged; the Project is left as it was.
- The mode line can say "edited" of a filtered file nobody changed, until Git looks at it.
- A filter that gives random text each time, as some encryption does, is always refused.
- With thousands of new files the ten seconds of a Snapshot are soon over.
