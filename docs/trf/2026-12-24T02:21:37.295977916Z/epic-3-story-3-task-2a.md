---
carried-out: 7551f9d
---

What the review of a977ebe, forking, found. Trials: scratchpad rev-fork/lab, run with `run.sh`; `mend1.el` with MEND=B is a mend of steps 1 to 4 that came out right there. The tests follow `docs/knowledge-base/writing-tests.org`.

1. `emacs-as-harness--check-out-snapshot`: `diff-tree` names no deleted file (`--diff-filter=d`), `restore` runs with `index.sparse=false`, and there is no `reset`: the index is the Snapshot's, and HEAD stays where the branch begins. So a folder that became a file, a sparse index, a deleted .gitattributes, and an ignored file or submodule the user added by hand come out right. A row for each in the table of what a fork begins with. (**UC-92: Fork a conversation with its files**, Main success scenario step 2 and Success guarantee; **IO-93: Where a Worktree and its branch are**, the paragraph on the writer.)

2. The files the user has outside a sparse checkout's folders, not committed, are in the fork of a Conversation that only reads: what differs between the Snapshot and its parent is restored too. (**UC-92**, Success guarantee.)

3. The fork's transcript is written in a time that grows with its length alone: go over the messages once for each section, and insert at point. A transcript of 400 Tool calls of 10 KB took 6 s, 1500 of 2 KB took 21. Compare the bytes with those written now. (**UC-92**, step 3.)

4. Quitting is held off from the end of the write until the fork is open. (**UC-92**, Extension 2a and step 4.)

5. Tests for what nothing holds: a forked answer with two Tools in one message, and characters outside ASCII. (**IO-23: Canonical transcript Tool call encoding**; **IO-45: Canonical transcript message encoding**.)

6. What the harness itself keeps in the Project, the session root and the Worktree root where they lie there, is left out of a Snapshot and of a new Worktree, by the same exclusion large files get; a file there that the user has committed is not left out, nor is a change to it. Nothing is said of it. Test: a Project that holds both roots, with one transcript committed. (**UL-18: Snapshot**; **IO-93: Where a Worktree and its branch are**, the paragraph on the writer; **ADR-24: Keep Snapshots as Git commits in the Project's repository**, Consequences.)

7. Move the citations in the code of UL-14 to UL-18, IO-87 to IO-93, ADR-21 to ADR-24. Run `elk test` and `elk test-4x`.
