---
carried-out: 5d36273
---

What the review of 4af4f4f, confined commands, found. It comes after epic-3-story-3-task-3.md, which changes the same files. It rests on `docs/knowledge-base/confined-commands.org`, "A named pipe holds a listing of Git's", "Which object directories a repository borrows from", and "What bubblewrap says where it cannot confine". The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 to 5 were tried on a copy of the code and came out right.

1. No named pipe holds Emacs. Before Git lists or adds the files of a Worktree, `emacs-as-harness--prepare-tree` and `emacs-as-harness--project-files` ask `find-program`, Emacs's own option, for `-type p` there, and signal "[path] is a named pipe, which Git would wait for" for the first. It took 13 ms over 30,000 files. Any pipe counts, not only those with a name Git opens: inside a repository a command made there are too many of these. Only in a Worktree, since only there do commands write. A time limit on each listing would hold Emacs for as long, again at each answer and each Tool. (**UC-36: Let a model run a project's commands**, Main success scenario step 2; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)
   - list_files and read_code give the model that error, and it can remove the pipe. (**IO-106: Tool interaction messages**, Each field: message.)
   - An answer is shown without a Snapshot. (**UC-96: Get the model's answer in a Conversation**, Extension 4a.)
   - The review and the merge say it as they say any error of Git's now.

2. In `emacs-as-harness--repositories-made`, sort a copy: `sort` changes the list whose cells the names left out share. (**UL-18: Snapshot**; **UI-142: The review of a Worktree's changes**, case 10.)

3. Where a command ends with 1 and its output begins with "bwrap: ", give the error "cannot run a command: " and that line, not a result. No record has other words; it is how the error for a bwrap that is not installed begins. (**BR-77: No command runs unconfined without the user's approval**, Example 2.)

4. In `emacs-as-harness--settings-instead`, let through of a `config` also core.autocrlf, eol, fileMode, symlinks, ignoreCase, and precomposeUnicode, without which git status names files nobody changed. (**IO-95: What a Confined command can see**, Each field: repository.)

5. Bind read-only the object directories the repository borrows from, so that a clone made with --shared or --reference can be read. `git count-objects -v`, run in the Worktree by the harness, names each after "alternate: ", those they borrow from in turn too. A name in double quotes is read as a Lisp string and decoded as UTF-8; one that is not there is passed over. Only the object directory is shown, not the settings or files beside it. The file that names them is in the Git directory, which a command cannot write and the editing Tools refuse. (**IO-95**, Each field: repository; **UC-36**, Minimal guarantee.)

6. Three small ones in `emacs-as-harness-tools.el`:
   - `emacs-as-harness--settings-files` does not go into a folder that cannot be opened; the command, run by the same user, cannot either. (**IO-95**, Each field: repository.)
   - A command that holds a null character gets the error "the command holds a null character", as read_code's query does. Now what comes before it is run. (**IO-104: Arguments and results of run_command**, Each field: command.)
   - Where a directory the user made readable holds /home, HOME is a folder `home` in the harness's temporary directory for that command, given with `--tmpfs` after the readable ones. Now HOME names nothing there. (**IO-95**, Each field: home; **DD-24: Command settings**.)

7. Write these tests, and no more.
   - One table, in `test/emacs-as-harness-command-test.el`, from what makes the pipe to the Snapshot, the review, list_files, and read_code: `.gitignore`, `lib/.gitattributes` with a changed file beside it, and `HEAD` of a repository in the Worktree. No Snapshot, and the error with its path from the other three. Give each a time limit from outside Emacs, since without step 1 the test itself hangs. (**UC-36**, step 2.)
   - One more row in the table of repositories made, in `test/emacs-as-harness-worktree-test.el`: a submodule given a `.git`, and a second repository whose name comes before it. Both are named, and the second is not in the tree. (**UL-18**; **UI-142**, case 10.)
   - A bwrap that begins with "bwrap: " and ends with 1, first on the `exec-path`: the error, and the command has not run. (**BR-77**, Example 2.)
   - In a Project with core.autocrlf true and a committed file with CRLF, git status inside says nothing; and a setting of another name is not seen. (**IO-95**, Each field: repository.)
   - In a clone of a clone, each with --shared, git log inside gives the first commit, and the `config` of neither source can be read. (**IO-95**, Each field: repository.)
   - One table for step 6: an unreadable `hooks` folder, a null character, and /home readable, where a file can be written in HOME. (**IO-95**; **IO-104**.)
   - With a provider's limit of one second, a command that takes two gives its result. (**BR-44: A Tool's operation ends once, and in time**, Rule, "a command a model runs has a limit of its own".)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-36: Let a model run a project's commands**.)

Known, and left:
- A new file that cannot be read, or a tracked file made a pipe, still costs the whole Snapshot, and the review says Git's words with the file's name. `git add --ignore-errors` takes in the rest, but the file would then be missing from the Snapshot and the merge, and nothing would say so.
- A command whose own first words are "bwrap: ", with status 1, is taken for one that did not run.
- A pipe made by a command still running, between the look for pipes and Git's, while the user reviews or merges, is not caught.
- The alternates of a submodule's repository are not bound.
- With / readable, the command cannot write in /tmp.
- Settings from outside the repository, as core.autocrlf in ~/.gitconfig, are not given to a command.

Also, from epic-3-story-3-task-3.md: where copying one ignored file fails partway, delete what that copy wrote, and only that; one test, with `copy-file` made to write a part and then fail. (**UI-124: The reply where an ignored file is not copied**.)
