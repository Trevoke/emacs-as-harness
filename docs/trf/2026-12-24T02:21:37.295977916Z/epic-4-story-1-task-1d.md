---
carried-out: 41f518e
---

A Project's Git filters run confined on a Worktree's files. It comes after epic-4-story-1-task-1c.md. It rests on `docs/knowledge-base/confined-commands.org`, "git add with a repository's filters, inside bubblewrap" and "bubblewrap keeps the environment it was started with", and on `docs/knowledge-base/git-snapshots.org`, "Which calls of Git run a repository's own programs". The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 to 7 were tried on a copy of 7acca12 and came out right, with git-lfs 3.8.0 too.

1. An empty directory over hooks. In `emacs-as-harness--settings-files`, treat a folder named hooks beside a HEAD as one that cannot be listed: it is not gone into, and it already gets the empty directory. That covers those of submodules. (**IO-95: What a Confined command can see**, Each field: repository.)

2. `emacs-as-harness--repositories-made` no longer calls `git diff-files`. It ran a clean filter, unconfined, as the model left it, for a file as new as the index; the knowledge base says it runs none, which holds for other files only. Ask its `holds-git` of every tracked file instead, looking for the .git first: 0.1 s for 30,000 files. (**BR-80: A Project's Git filters run confined on a Worktree's files**, Rule.)

3. One function in `emacs-as-harness-tools.el` says which settings Git needs inside, or nil where none names a filter. It reads `git config --list -z` in the Worktree, so the user's own settings, the system's, and included ones count. A filter is a `filter.NAME.clean`, `smudge`, or `process` that is not empty; the last value of a setting holds. Where it gives nil, everything goes on as now, and nothing runs under bubblewrap. It is asked for a Worktree only: in the Project itself the files and filters are the user's. (**BR-80**, Rule and Example 1.)
   - Taken are the filters and, of core, autocrlf, eol, safecrlf, filemode, symlinks, ignorecase, precomposeunicode, checkRoundtripEncoding, sparseCheckout, sparseCheckoutCone, and index.sparse. Nothing else is, so no token of another setting goes in.
   - `filter.NAME.required` is true for each, whatever the user has: without it Git stores a file as it is where the filter fails or is not there. (Rule, "never stored unfiltered".)
   - A filter with no process and only one of clean and smudge gets `cat` for the other, or `required` makes Git fail on it.

4. One function starts a shell script of Git's calls confined, does not wait, gives nil or the reason once it ends, and returns what ends it. A second one waits for it, and ends it on C-g. (**ADR-26: Confine commands with bubblewrap**, Decision.)
   - Let `emacs-as-harness--command-arguments` give all but the last three arguments, `sh -c` and the command, so that both share it, and start with `emacs-as-harness--start-confined`. Bind `default-directory` to a full path: with the environment empty, "~" leads nowhere.
   - After those arguments: the Worktree read-only, but for a fork; the directory with the copy of the index writable, with `GIT_INDEX_FILE` and `GIT_OBJECT_DIRECTORY` in it, and the Project's objects as `GIT_ALTERNATE_OBJECT_DIRECTORIES`, in double quotes.
   - `lfs` in the Project's Git directory writable where it is there; where a filter is named lfs, make it first.
   - The settings of step 3 as `GIT_CONFIG_COUNT` and its pairs, and after them core.fsmonitor, core.hooksPath, core.ignoreStat, and submodule.recurse as the harness sets them now.
   - The user's own ignore and attributes files are not seen inside. Give a copy of the first, core.excludesFile or `git/ignore` in `XDG_CONFIG_HOME` or ~/.config, and one of what `git var GIT_ATTR_SYSTEM` and `GIT_ATTR_GLOBAL` name, in that order. Without them files the user ignores would go into the Snapshot.
   - The reason: "bubblewrap (bwrap) is not installed", else the line `emacs-as-harness--git-words` finds, else bubblewrap's.

5. The tree of a Worktree with filters. One script does `add`, `write-tree`, which can run a clean filter too, and `pack-objects -q --revs --local --stdout` for the tree, and leaves the tree's name and the pack in the writable directory. Once it has ended, the harness takes both, only where they are ordinary files and no links, and brings the objects over with `unpack-objects`, which gives each the name its content has. (**BR-80**, Rule, Examples 2 to 4; **BR-18: Saving a Snapshot changes nothing the user has**.)
   - `emacs-as-harness--write-tree` waits for it: the review, the look before a merge, and what is then committed to the Worktree's branch. After a merge no other call runs a filter in the Worktree. (**UC-93: Merge a Worktree's changes into the project**, Main success scenario step 3 and Extension 1a.)
   - `emacs-as-harness--save-snapshot` does not wait. The ten seconds and C-c C-k end the whole script, `write-tree` included. (**UC-96: Get the model's answer in a Conversation**, Extension 4a.)

6. A fork's files, in `emacs-as-harness--check-out-snapshot`. (**UC-97: Fork a conversation with its files**, Main success scenario step 2 and Extension 2a; **UI-143: The reply where a Conversation cannot be forked**, case 2.)
   - Ask for the filters after the Worktree is made, and for the files to restore first, giving them to `restore` in a file with `--pathspec-from-file`.
   - With filters, one script, the Worktree writable: `read-tree --reset` of the Snapshot; `checkout-index -f -u -z --stdin` of the files without a filter, `ls-files -z -- ':(attr:!filter)'`, then of the others, `':(exclude,attr:!filter)'`; the `restore` as now; `read-tree --reset HEAD`. In this order a smudge filter that is a script of the Project is there before it is needed; with `read-tree -u` it was not.
   - `read-tree --reset HEAD` takes the place of `reset -q`, which writes ORIG_HEAD into the Git directory.
   - Then copy the index to its place, only where it is an ordinary file and no link.
   - Without filters, as now.

7. The review says 'Cannot review: [reason].' with `user-error`, for whatever keeps the tree from being written: a named pipe too, whose error now stands after "progn: ". The row of the pipe test for the review changes with it. At a merge it stays 'Not merged: [reason].' (**UI-142: The review of a Worktree's changes**, case 12; **UI-120: The reply to a merge**, case 3.)

8. Write these tests, and no more, in `test/emacs-as-harness-command-test.el`.
   - One table, from the filter to whether there is a Snapshot, what it holds, and what the review says: (**BR-80**, Examples 1 to 4; **UI-142**, case 12.)
     - none: right, and bubblewrap is not started;
     - a clean script of the Project that the model changed to write a file beside the Project too, with a committed file it filters: filtered, and no such file, looked for after each call of Git;
     - the program in the home directory, `required` not set: no Snapshot, no answer to fork at, and the reason;
     - a clean filter that ends with 3: the same, and the file's own text is no object of the repository;
     - a filter only in the user's own settings, with a file only the user's own ignore file names: filtered, and that file left out;
     - no bwrap: 'Cannot review: bubblewrap (bwrap) is not installed.'
   - A process filter of a few lines of sh, as git-lfs has one: the Snapshot, and a fork with the file smudged. The script tried is `/tmp/claude-1000/s/346669309136/scratchpad/plan-e4s1t1d/proc.sh`. (**BR-80**, Rule; **UC-97**, step 2.)
   - A fork where clean and smudge are scripts of the Project, the smudge named later than the file: the file is smudged, and git status names only what the source had not merged. (**UC-97**, step 2.)
   - A clean filter that sleeps, with a limit of one second: the answer without a Snapshot, and no process left. (**UC-96**, Extension 4a.)
   - A merge of a changed smudge script: the Project has the file as the new script gives it. (**BR-80**, Example 5.)
   - A row more where a command looks for settings: hooks and modules/m/hooks list nothing. (**IO-95**.)

9. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Then try it once with git-lfs itself. (**BR-80**.)

git-lfs: its program works where it is in a system directory or, on Guix, in a profile, since PATH has its links followed into /gnu/store. One in ~/bin or ~/go/bin is Example 3, until the user names that directory in `emacs-as-harness-command-readable`.

What it costs, with 3000 files: a Snapshot or review 0.65 s where it took 0.1; with 3000 new files 1.7 s for 0.35; a fork 0.7 for 0.6. Starting a Snapshot holds Emacs for 0.1 s, as without filters.

Known, and left:
- Filters count where the settings name them, used by the Project or not. Where the user has git-lfs set up for all repositories, every Worktree's Snapshots go through bubblewrap, and there are none without it. BR-80 has it so.
- A file of git-lfs that is not in the store cannot be fetched, there being no network, so an answer with such a file cannot be forked at.
- A store that lfs.storage puts outside the Project's Git directory cannot be written.
- A process filter that offers only one of clean and smudge fails where the other is needed.
- `git worktree add` runs the smudge filter unconfined, as in the commit checked out: the user's own.
- hooks that is a symbolic link to another folder in the Git directory leaves that one in sight.
- Not tried: a sparse checkout with filters.
