---
carried-out: 5fc112d
---

What the second review of forking, of 7551f9d, found. Trials: scratchpad rev-fork2/lab, run with `run.sh`; `mend3.el` is a mend of steps 1 and 2 that came out right there, with the 25 tests on forks, Snapshots, and Worktrees. The tests follow `docs/knowledge-base/writing-tests.org`.

1. The index of a fork's Worktree is as that of any other: `reset -q` runs last, after `restore`; then only what the Snapshot adds and Git ignores, and new submodules, are put back in it with `update-index --add --cacheinfo`. Without it, a new file that comes to be ignored, or grows over 50 MB, stays in the fork's review, Snapshots, and merge. Test: `build.log` written, a fork, then `*.log` ignored in the fork: the review does not have it. The rows of task 2a stay as they are and pass. (**UL-15: Snapshot**; **UC-77: Fork a conversation with its files**, Success guarantee; **UI-119: The review of a Worktree's changes**.)

2. What differs between the commit the fork's branch is at and the Snapshot is restored too, so that a file outside a sparse checkout's folders that the user committed by hand in the source is there. A row in the same table. (**UC-77**, Success guarantee.)

3. The files left out are given to `git add` in a file, by `--pathspec-from-file` with `--pathspec-file-nul`, in the directory that is made for the index: 40,000 as arguments were too many. Test: more names than an argument list holds, made without as many files if that can be. (**UC-75: Get the model's answer in a Conversation**, step 4; **UC-76: Change a project in a Worktree**, step 1.)

4. The names of the harness's own transcripts are matched to their end: `ses_`, letters and digits, `.org`, and what `make-temp-file` adds after it; `ses_plan.organizer`, `ses_a.org.md`, `ses_plan`, and `ses_b.org/x` are the user's. Those rows in the test of what is left out, and a Project reached by a link. (**UL-15**, "what the harness itself keeps there".)

5. Run `elk test` and `elk test-4x`.
