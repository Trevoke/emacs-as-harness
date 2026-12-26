---
carried-out: 9ad39ce
---

Three small mends from the second review of confined commands, of commit 5d36273. It comes after epic-3-story-3-task-3a.md. The tests follow `docs/knowledge-base/writing-tests.org`.

1. In `emacs-as-harness--refuse-pipes`, give `find` the option `-ignore_readdir_race`, so that files that go away while it looks cost no Snapshot, review, or listing. Tried by the reviewer: 39 of 60 runs failed without it, none with it. (**UC-36: Let a model run a project's commands**, Main success scenario step 2; **UI-142: The review of a Worktree's changes**.)

2. There too, refuse of the folders that cannot be listed only one that can be entered, since only there does Git wait for a pipe it cannot be told of. One of mode 000 costs nothing, as before 5d36273. Say it as for a pipe, with the path from the Worktree's root and not in `find`'s words. (**UC-36**, step 2; **IO-109**.)

3. Where the look for files of settings passes over a folder that cannot be listed, put an empty directory over that folder, so that a command cannot read a file of settings there by its name. (**IO-95: What a Confined command can see**, Each field: repository.)

4. A test row for each, seen to fail first: for 1, a `find` made to report a file that went away, or whatever shows it without a race; for 2, a folder of mode 000 beside the one of mode 0300; for 3, `modules/m` of mode 0300 with a made-up token in its `config`. Run both test commands.

Known, and left: a command that means harm can still hold Emacs, by a repository whose `commondir` or `[include]` names a device, or by a file of settings made very long. It takes a time limit on each listing of Git, run as a process.
