---
carried-out: false
---

What the review of a977ebe, forking, found. Trials: scratchpad rev-fork/lab, run with `run.sh`; `mend1.el` with MEND=B is a mend of steps 1 to 4 that came out right there. The tests follow `docs/knowledge-base/writing-tests.org`.

1. `emacs-as-harness--check-out-snapshot`: `diff-tree` names no deleted file (`--diff-filter=d`), `restore` runs with `index.sparse=false`, and there is no `reset`: the index is the Snapshot's, and HEAD stays where the branch begins. So a folder that became a file, a sparse index, a deleted .gitattributes, and an ignored file or submodule the user added by hand come out right. A row for each in the table of what a fork begins with. (**UC-77: Fork a conversation with its files**, Main success scenario step 2 and Success guarantee; **IO-87: Where a Worktree and its branch are**, the paragraph on the writer.)

2. The files the user has outside a sparse checkout's folders, not committed, are in the fork of a Conversation that only reads: what differs between the Snapshot and its parent is restored too. (**UC-77**, Success guarantee.)

3. The fork's transcript is written in a time that grows with its length alone: go over the messages once for each section, and insert at point. A transcript of 400 Tool calls of 10 KB took 6 s, 1500 of 2 KB took 21. Compare the bytes with those written now. (**UC-77**, step 3.)

4. Quitting is held off from the end of the write until the fork is open. (**UC-77**, Extension 2a and step 4.)

5. Tests for what nothing holds: a forked answer with two Tools in one message, and characters outside ASCII. (**IO-23: Canonical transcript Tool call encoding**; **IO-45: Canonical transcript message encoding**.)

6. Run `elk test` and `elk test-4x`.
