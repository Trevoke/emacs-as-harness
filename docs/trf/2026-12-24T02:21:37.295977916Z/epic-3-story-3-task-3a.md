---
carried-out: f56eee2
---

What the review of cb74201, copying ignored files, found. It comes after epic-4-story-1-task-1a.md, which changes the same functions. It rests on `docs/knowledge-base/git-snapshots.org`, "A copy keeps the time of its original, not of its writing" and "What a copy into a new Worktree follows". The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 and 2 were tried on a copy of the code and came out right.

1. The review names every ignored file but the copies nobody has written since. Now it goes by the status change time alone, so it hides a file the model wrote earlier that only became ignored later, or one in a folder that was renamed. (**UI-137: The review of a Worktree's changes**, case 3; **UC-93: Merge a Worktree's changes into the project**, Stakeholders and interests, i1.)
   - `emacs-as-harness--copy-ignored` writes into the file `emacs-as-harness-given` the names of the copies it kept, with a null character between them, as UTF-8 with Unix line ends.
   - `emacs-as-harness-review--written-since` reads them in the same coding, which is also that of the review's own listing, and puts them in a hash table. It names a file that is not among them, or whose status change time is later than that of `emacs-as-harness-given`.
   - Without that file all are named, as now. With an empty one, from before this change, all are named too. Nothing else reads it.

2. No folder that holds a copy is open to others where the Project's is not. In `emacs-as-harness--copy-files`: (**IO-101: The ignored files a Worktree is given**, the paragraph on the writer, "copies them as they are".)
   - Before the first copy goes into a folder, set that folder and each one above it, up to the Worktree's own, to mode 700, once for each. Do so after the look at its true name, so that nothing outside the Worktree is changed.
   - Once all files are copied, give each of these the modes of the same folder in the Project, with 700 added for the owner: without that, `git worktree remove` could not empty a folder of mode 555, as Go's module cache has them.
   - Folders Git made are among them, not only those the harness made: Git gives a tracked `src/` mode 755, whatever the Project's has, and `src/.env` would be open in it.

3. Write these tests, and no more.
   - One table, in `test/emacs-as-harness-review-test.el`, from what the model does to the names under "Left out, since Git ignores them": a fork whose Snapshot has `gen/x.sh`, and whose .gitignore then gets `gen/`; tracked `src/` renamed to the ignored `build/`; the copy `cache/x` renamed to `cache/y`; and a copy whose name has a line break, written to, which is shown with `\N{U+000A}`. Each names its files, and not the copies left alone. In the last, wait for a later status change time, as the test there does. (**UI-137**, case 3 and the character that cannot be seen.)
   - One row more in the table of copying, in `test/emacs-as-harness-worktree-test.el`: a new folder of mode 700, a tracked one of mode 700, and one of mode 555, each with a named file. While a file is copied its folder has 700; afterwards they have 700, 700, and 755. (**IO-101**, the paragraph on the writer.)
   - One row more there: with an entry in `file-name-handler-alist` that signals an error for `*.odd`, `a.odd` is copied and nothing is told. Without the binding in `emacs-as-harness--copy-files` it is told of as not copied. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

4. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UI-137: The review of a Worktree's changes**.)

Known, and left:
- A named, ignored folder that cannot be listed is passed over without a word. Git ends with 0 and says it only as a warning; with `--directory` it names such a folder at the top, but not one inside a folder it can list. (**UI-124: The reply where an ignored file is not copied**.)
- Where the model puts a folder of older files in the place of a copied one, a file with the same name as a copy is not named; the others are.
- An ignored folder the model has made unreadable is not named in the review, for the same reason as the first.
- Ignored files inside a submodule are not told of, since the Worktree has none of its files.
- A hard link to a password file, or a backup of one, is copied. (**ADR-18: Keep the harness's Tools out of password files and encrypted files**, Consequences.)
- Empty folders left by copies taken back stay.
