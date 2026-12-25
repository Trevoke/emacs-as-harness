---
carried-out: 5a87107
---

It rests on `docs/knowledge-base/git-snapshots.org`, "A snapshot leaves the working tree, index and branch alone" and "What a Snapshot costs". The tests follow `docs/knowledge-base/writing-tests.org`.

Looked at first, as ADR-15 asks: vc has no command that commits the files without touching index or branch (`vc-git-stash-snapshot` makes a stash, which BR-18 excludes). `emacs-as-harness--write-tree` and `--commit-files` do it already, but hold Emacs until Git is done. The answer comes in a process's filter, where C-g does nothing, so a slow `git add` there could not be ended.

1. Leave out large files: those Git does not know and does not ignore (`ls-files -o --exclude-standard -z`) of more than 50 MB, 50,000,000 bytes. Give `add -A --sparse` each as `:(exclude,top,literal)NAME` after `-- .`. Do it in the function that writes the tree, so that it holds for the Worktree's first commit as well. A file that is committed or staged is never left out. (**UL-15: Snapshot**, definition; **IO-88: Where a Worktree and its branch are**, the paragraph on the writer; **ADR-22: Keep Snapshots as Git commits in the Project's repository**, Consequences.)
   - Where a Conversation that can edit is started, the user is told which: 'Left out of the Worktree, being over 50 MB: [files].' The question "User message: " comes right after and takes the echo area, so a `message` before it is never seen. Given by a timer of 0 seconds from `minibuffer-with-setup-hook`, it stood beside the question until the next key, in a terminal. (**UI-117: The reply where files are left out of a new Worktree**, its words; **UC-76: Change a project in a Worktree**, Main success scenario step 1.)
   - A Snapshot and a review say nothing of them. (**UC-75: Get the model's answer in a Conversation**, step 4.)

2. Cut `emacs-as-harness--write-tree` so that its `add` can be waited for or not. What comes before it and after it takes some hundredths of a second and can hold Emacs. The callers of now go on waiting. (**ADR-22**, Decision; **BR-18: Saving a Snapshot changes nothing the user has**, Rule.)

3. Write the function that saves the Snapshot of an answer: it begins `git add` with `make-process`, in the environment `emacs-as-harness--git` gives its own calls, on the Conversation's Worktree, or where it has none on its Project. Its sentinel writes the tree, commits it as `--commit-files` does, and sets the ref with `update-ref`. It hands on the ref, or nil where anything fails, and returns a function that ends the process. (**UC-75**, Main success scenario step 4 and Extension 4a; **IO-25: Where a Snapshot is kept**, Format and the paragraph on the writer.)
   - The number is that of the Conversation's answers so far and one more; an answer is an assistant message without tool_calls.
   - The parent is the commit checked out there; without one, none.
   - The copy of the index is taken away however it ends.
   - Where there is no repository, nil comes at once, without a word.

4. In `emacs-as-harness--agent-loop`, where an answer comes, save the Snapshot, and only then add the answer and 'answered. Until then the status stays running, so that no message is sent in between. (**UC-75**, step 4; **IO-45: Canonical transcript message encoding**, Each field: snapshot.)
   - The ref goes with the message as `snapshot`, through `emacs-as-harness--add` to the transcript's drawer.
   - After ten seconds, or when the user presses C-c C-k, the process is ended and the answer is added without a Snapshot, with 'answered and not 'stopped, and no 'Stopped: ...'. The same holds for a stop from the list or by an Extension. (**UC-75**, Extension 4a.)
   - `emacs-as-harness--stop` clears the run before it calls what drops it, so `--while-running` would lose the answer there.
   - An error in any of it is Extension 4a, not 3d: the answer is added all the same.

5. `emacs-as-harness--read-transcript` accepts the field already and throws it away. Have it keep it in the message, and have `emacs-as-harness--sent-message` leave it out of what the provider is sent. (**IO-45**, Each field: snapshot; **UC-73: Resume a conversation**, Main success scenario step 2.)

6. Write these tests, and no more, in `test/emacs-as-harness-worktree-test.el`, through a Conversation with a mock provider:
   - A Project with a file changed, staged, deleted, untracked, and ignored, and a stash: after two answers with an edit of the user's between them, `refs/emacs-as-harness/[session_id]/1` and `/2` hold the files as they were at each, without the ignored one; `git status`, the stash list, the index's bytes, the branches, and HEAD are as before. The parent is HEAD. (**BR-18**, Examples 1 and 2; **IO-25**, Example.)
   - One that can edit: the Snapshot has the model's edit, and its parent is the commit of the Worktree. (**UC-75**, step 4; **UL-15**.)
   - The transcript names the ref; once resumed, the next answer is /2 or /3 as it should be, and the request to the provider has no `snapshot`. (**IO-45**, its third Example.)
   - Answers without a Snapshot, each shown and written, the Conversation waiting: a Project without a repository; a `git add` that fails; one that takes too long, with the limit made short; C-c C-k in the midst, which says nothing. No process and no copy of an index is left. (**UC-75**, Extension 4a.)
   - While a slow filter keeps `git add` at work, a timer of the test's goes on, and a message sent gets `running`. (**UC-75**, step 4.)
   - A file over the limit, the limit made small: a new one is in neither the Snapshot nor a Worktree made then, a committed and a staged one are in both; a name with "[", "*", and a space. The user is told of it where the Worktree is made, and not at the answer. (**UL-15**; **IO-88**; **UI-117**, Example.)

7. Try it in a terminal Emacs with a HOME of its own, in a throwaway repository, with the mock provider: answers come as before, `git log --all` shows the refs, and `git gc --prune=now` keeps them. (**ADR-22**, Consequences.)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-75**.)

Known, and left:
- Emacs quit or killed while a Snapshot is saved loses the answer: a few hundredths of a second in most Projects, ten seconds at most.
- Files marked assume-unchanged or skip-worktree are in the Snapshot as Git last knew them. A submodule and a repository inside are there as a commit's name alone.
- Text not saved in a Buffer is not in it.
- What the user changes while the Snapshot is taken may or may not be in it.
- An untracked file, one with a secret included, is in the Project's repository from the first answer on, also for a Conversation that only reads. ADR-22, Consequences, has it so.
