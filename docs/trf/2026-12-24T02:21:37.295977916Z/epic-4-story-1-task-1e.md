---
carried-out: 280902d, but for the check of forks
---

Mends of running a Project's Git filters confined, from the review of 41f518e. It is built after epic-4-story-1-task-2.md, whose step 4 it changes. It rests on `docs/knowledge-base/git-snapshots.org`, "Which calls of Git run a repository's own programs" and "What Git's calls do that matters to filters", and on `docs/knowledge-base/confined-commands.org`, "git add with a repository's filters, inside bubblewrap". The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 to 6 were tried on a copy of 098ed68 with task 2 on it.

Steps 1 to 7 follow the records as they stand. Steps 8 to 10 wait for the record keeper's answers to questions 61 to 63.

1. No call of Git outside bubblewrap runs a filter in a Worktree. Git cleans files as new as the index whenever it writes one, and so ran the model's filter in `--add-back` and after a merge. (**BR-80: A Project's Git filters run confined on a Worktree's files**, Rule.)
   - The place is `emacs-as-harness--call-with-git`, which every such call goes through. Where its directory is under the Worktree root, it adds to the settings it already gives, for every filter Git's settings name there, `clean`, `smudge`, and `process` empty and `required` false. Make the settings a list of pairs, so that the count is counted; `emacs-as-harness--start-filtering` can make its variables with the same function.
   - The names come from `git config -z --name-only --get-regexp '^filter\.'`. A call of `git config` itself is left as it is, in `emacs-as-harness--run-git` by its first argument: `emacs-as-harness--filter-settings` and the review's `emacs-as-harness-review--filter-p` have to read what the user has.
   - The Project's own directory is not under the root, so `git worktree add` and the merge go on as now. (**BR-80**, Example 5.)

2. What a script leaves is not trusted. (**BR-80**, Rule; **BR-17: User source state changes only by a change the user approved**, Rule.)
   - `unpack-objects` gets `--strict`, which refuses a tree that names what is not there. Of the file with the tree's name only the first 100 bytes are read.
   - A fork's index is never taken from the script. Before it: `read-tree --reset` of the Snapshot in the new Worktree, then `sparse-checkout reapply` where core.sparseCheckout is true, both outside, with no file there yet; the script gets a copy. After it, outside: `read-tree --reset HEAD`, then `update-index -q --refresh`, whose status does not matter. The script keeps only its two `checkout-index`, now without `-u`, and the `restore`. (**UC-83: Fork a conversation with its files**, Main success scenario step 2.)

3. A sparse partial clone: `pack-objects` gets `--missing=allow-any`. With `--strict` outside, a Snapshot, a review, and a fork then work there. (**UC-81: Get the model's answer in a Conversation**, Main success scenario step 4; **UC-82: Merge a Worktree's changes into the project**, Main success scenario step 1.)

4. Bringing the objects over no longer holds Emacs. (**UC-81**, Extension 4a; **ADR-5: Send provider requests asynchronously**, Decision.)
   - One function starts the script, then `unpack-objects` as a process, and gives the tree or why there is none; what it returns ends whichever of the two is running. `/bin/sh` gives the process the pack as its input.
   - `emacs-as-harness--save-snapshot` uses it under its ten seconds and its stop; `emacs-as-harness--write-tree` waits for it as `emacs-as-harness--filter` waits, with one function for the waiting.

5. Temporary directories. (**BR-18: Saving a Snapshot changes nothing the user has**, Rule.)
   - `emacs-as-harness--prepare-tree` takes `file-truename` of the one it makes. With TMPDIR a symbolic link, a file over 50 MB left no Snapshot.
   - `emacs-as-harness--save-snapshot` puts its `end` on `kill-emacs-hook` while it runs, as `emacs-as-harness--run-command` does.
   - One that cannot be deleted, as where a filter left a folder of mode 000 in it, does not fail a review or a fork.

6. What a filter says goes through `emacs-as-harness-escape-unseen`, where `emacs-as-harness--start-filtering` gives the reason. (**UI-125: The review of a Worktree's changes**, its words and case 12.)

7. Write these tests, and no more, in `test/emacs-as-harness-command-test.el`.
   - A clean filter that is a script of the Project, which the model changed to write a marker beside the Project: no marker after a fork whose source has an ignored file added by force, and none after a merge. At the merge, look for it after each call of Git in the Worktree, since the Project may run the merged filter itself. (**BR-80**, Rule and Example 2.)
   - One table of what a filter does to what the script leaves, each with no Snapshot and the Project's `git fsck` as before: the pack a link to another file; the pack a named pipe; the pack swapped for a tree that names a missing file. Let the test's own script stand in for `emacs-as-harness--tree-script`, so that no race is needed. (**BR-80**, Rule.)
   - Rows more in the table of filters:
     - a clean filter that writes to a tracked file of the Worktree: the file is as it was (**BR-18**, Rule);
     - one that prints `git config --list` into its file, with `http.extraHeader` set in the Project: the Snapshot's file does not have it (**BR-80**, Rule);
     - one that ends with 1 and an escape character in its words: the review says it by its number (**UI-125**, case 12);
     - a filter with TMPDIR through a link and a large new file: a Snapshot.
   - The sparse fork of task 2, in a clone made with `--filter=blob:none --sparse`: the same files. (**UC-83**, step 2.)
   - Then cite the records over what reifies them, and run `elk test` and `elk test-4x`.

8. Once question 61 is agreed: filters that give other text confined are found when a Worktree is made. (**BR-80**, a successor.)
   - After `git worktree add`, where the settings name filters and `ls-files -- ':(exclude,attr:!filter)'` names a file, write the tree as for a Snapshot, but with `add --renormalize -- ':(exclude,attr:!filter)'` for `add -A`. It cleans every filtered file again, whatever the index says.
   - Where that tree is the commit's, all is well. Where it is not, do the same in the Project, with a copy of the index in a file of its own, `read-tree` of the commit first, and the user's filters as they are; where the two trees are the same, all is well too. This is what tells a file the user committed unfiltered from a filter that gives other text.
   - Where they differ, write the names of the files, from `diff-tree` of the two trees, into the Worktree's Git directory, beside the mark of the given files, where no command can write. `emacs-as-harness--prepare-tree` gives an error with them while that file is there, so there is no Snapshot, and the review says why. A filter that fails is not marked: Example 3 or 4 says it each time.
   - Tests: a filter that puts @HOME@ for HOME, with a file that holds it: no Snapshot, and the reason names the file; a file committed as it was before the filter was set: a Snapshot.

9. Once question 62 is agreed: a filter reads git-lfs's store, and can only add to it. (**BR-80**, a successor.)
   - `lfs.storage` among the settings given inside names a directory in the temporary one, and `.git/lfs` is no longer bound writable, nor made. git-lfs finds what is in the user's store by itself, by way of GIT_ALTERNATE_OBJECT_DIRECTORIES, which is given already.
   - The process of step 4 first copies over, for each `??/??/NAME` there that is an ordinary file, not in the store yet, and whose SHA-256 is NAME: `cp` beside its place, then `mv`.
   - Where `.git/lfs` is a symbolic link, bind the directory it leads to, read-only.
   - Test, with a clean filter of a few lines of sh in place of git-lfs: it changes and deletes what is in `.git/lfs/objects`, leaves one object rightly named and one wrongly in the `lfs.storage` Git tells it: the store has what it had, and the first.
   - Where the answer is no, bind the directory a link leads to writable, and leave the rest.

10. Once question 63 is agreed: visiting a file of a Worktree in Emacs does not run its filters. (**BR-80**, a successor.)
   - An `:around` advice on `vc-git-state`, the one function by which Emacs asks for `git status` on its own: under the Worktree root it is called with the variables `emacs-as-harness--call-with-git` gives. No option of the user's is touched, and elsewhere nothing changes.
   - Test: visiting, reverting, and saving a file of the same length as the committed one leave no marker; the mode line still says that it is edited, and `project-current` finds the Worktree.

Known, and left:
- A fork's index does not say when its filtered files were written, so each Snapshot and review there cleans them all again: 8 s with 3000 files and a filter started for each, 2 s with 300 MB of git-lfs, so a fork of a very large such Project gets no Snapshots. Copying the script's index would avoid it, and trust what the model's filter can write.
- The ten seconds now cover the bringing over: 8000 new files with two of 30 MB came near them.
- Each call of Git in a Worktree asks for the filters' names first, about 3 ms. A review took 0.17 s where it took 0.12.
- A temporary directory in which a filter left a folder of mode 000 stays.
- A file an LFS store named by the user's own `lfs.storage` holds is not found inside.
- Text the model writes that a filter would have changed by HOME or a token is not noticed: step 8 sees only what is committed.
- C-x v =, and programs such as Magit, run the filter as it is in the Worktree, when the user calls them.

Settled in TRF-83: steps 8 to 10 are agreed as they stand here, so is showing the directories of `emacs-as-harness-command-readable` to filters (question 60; DD-24). Of git-lfs's store, a filter's new file is brought over only where its SHA-256 is its name. (**BR-80**.) Where the check of step 8 fails, the user makes a new Worktree once the filter is mended. Known, and left: the check sees only what is committed; a token the model writes later for the first time, which a filter misses confined, is seen in the review alone.

From task 2: `git sparse-checkout reapply` runs only where the file of patterns is there too (`rev-parse --git-path info/sparse-checkout`). With `core.sparseCheckout` true and no such file, it marks every file, and the fork silently lacks them. A row of the sparse checkout's test, seen to fail first. (**UC-83: Fork a conversation with its files**, Success guarantee.)

Found while building: `git worktree add` for a fork is given `--no-checkout`, so step 8's check has no files there. A fork is checked in a throwaway detached Worktree of the Project's last commit, made under the Worktree root by Git and removed by Git right after, whatever the check gave and at C-g too; never in one of the fork's own first commit, which can hold the model's scripts. Where its source has a Worktree that was checked with the same settings, its mark can be taken over instead, if that is less. A test row: a fork of a Conversation without a Worktree, with the HOME filter. (**BR-80**, Rule, "When a Worktree is made".)
