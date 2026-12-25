---
carried-out: false
---

It is begun once questions 1 to 3 of epic-3.md are settled and their records stand: where a step names IO-84, UC-68, or UI-104, take the successor. It comes after epic 5's mends. It rests on `docs/knowledge-base/git-snapshots.org`, above all "A Worktree that begins with a commit of the files as they are" and "Making a Worktree with git". The tests follow `docs/knowledge-base/writing-tests.org`.

1. In `emacs-as-harness.el`, add the option `emacs-as-harness-worktree-root`, in the style of `emacs-as-harness-session-root` beside it. (**DD-23: Worktree root defcustom**.)

2. Give a function that commits the files of a directory as they are, and returns the commit. User story 3 uses it for Snapshots. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision; **UC-68: Change a project in a Worktree**, Main success scenario step 1, "uncommitted changes included".)
   - On a copy of the index, in a temporary file named by GIT_INDEX_FILE: `add -A`, `write-tree`, then `commit-tree` with the commit checked out as its parent, or none where there is none yet. The copy is deleted, however it ends.
   - Run Git by `emacs-as-harness--call-with-git`, with hooks turned off there as fsmonitor is, and with emacs-as-harness as author and committer in the environment, since the user may have named none.
   - `vc-git-command` mixes Git's warnings into the output. Take as the id only what is one; anything else is an error, with what Git says.

3. Give a function that makes the Worktree of a session_id and a Project: `git worktree add -b` with IO-84's branch and directory, from that commit. An error has Git's words, the line that begins with "fatal: " or "error: " without the rest. Where the directory would be in the Project, links followed, signal that before Git is asked anything. (**IO-84: Where a Worktree and its branch are**, Format and Each field; **UI-104: The reply where a Worktree cannot be made**.)

4. Give a function that takes such a Worktree away again, with `git worktree remove --force`, its branch, and the directory named for the session_id where it is empty. It is for one that no model has worked in; step 6 alone calls it. (**UC-68**, Extensions 1a and 2a.)

5. Give a function from session_id and Project to the Worktree's directory, or nil where there is none. Ask it whenever the files are needed, and keep nothing in the Conversation, so that a resumed Conversation has its Worktree again. (**BR-67: A Conversation with a Worktree works on the Worktree's files**, Rule; **IO-84**, Format.)
   - `emacs-as-harness--use-tools` gives it as the Tools' `:root`, and the Project's root where it is nil.
   - `--start-conversation` takes AGENTS.md from it.
   - The Conversation's root stays the Project's, in the transcript, in the list, and for an Extension that reads it. (**IO-16: Canonical Org transcript encoding**, Each section: PROJECT; **IO-72: What an Extension can do with a Conversation**, Each field: root.)

6. Let `emacs-as-harness--start-conversation` make a Worktree where it is asked to: after the transcript is created and before the first message is read. (**UC-68**, Main success scenario steps 1 and 2.)
   - The transcript cannot be created: as now, and no Worktree is made. (**UI-56: The reply where a transcript cannot be created**.)
   - The Worktree cannot be made: delete the transcript and what there is of the Worktree, and say "Cannot make a Worktree: [what Git says]." (**UC-68**, Extension 1a.)
   - No first message, or C-g, also while Git works: delete the Worktree, its branch, and the transcript. (**UC-68**, Extension 2a.)

7. Add the command `emacs-as-harness-start-change`. All that `emacs-as-harness-start-conversation` does about the Project, the provider, and the prefix argument serves both; share it. (**UI-32: The command that starts a Conversation that can edit**; **UC-68**, Extensions 1b to 1d; **BR-60: The default provider answers unless the user chooses another**, Rule.)

8. A Tool that edits stays refused in a Conversation without a Worktree. In one that has a Worktree, `emacs-as-harness--carry-out` now goes on to the other checks and calls it; a Tool of the effect `runs` stays refused until epic 4. (**BR-22: Files are edited only in the Conversation's own Worktree**, Example 3; **BR-49: A request to a Tool is checked whole before the user is asked**, Rule.)

9. Write these tests, and no more, in a file of their own, `test/emacs-as-harness-worktree-test.el`, each in a throwaway repository with a HOME of its own:
   - The Project has a file changed, one staged, one deleted, one untracked, one made executable, one ignored, and a hook at post-checkout that would write a file. After the command and a first message, the Worktree is where IO-84 has it, on its branch, with all but the ignored file as in the Project, and `git status` there says nothing. In the Project, `git status`, `git stash list`, the index, and the branch are as before, and the hook has not run. (**UC-68**, Main success scenario step 1 and Minimal guarantee; **IO-84**, Format; **ADR-10**, Decision.)
   - A repository without a commit, and one without a name for the user in Git: the Worktree is made. (**UC-68**, Main success scenario step 1.)
   - With a file changed in the Worktree alone, read_file, list_files, and read_code give the Worktree's; a Conversation started without one gives the Project's. The provider is sent the Worktree's AGENTS.md. The same once the Conversation is resumed. (**BR-67**, Examples 1 and 2.)
   - One table of what leaves nothing behind, no directory, branch, or transcript, with what the user is told: a Project under another version control; a branch of that name already there; a Worktree root inside the Project, by a link too; a transcript that cannot be created; an empty message; C-g at the message; C-g while the Worktree is made. The branch that was there before stays. (**UC-68**, Extensions 1a and 2a; **UI-104**; **UI-56**.)
   - One table through the command, for what it shares with the other: no Project, no model, a prefix argument that asks for the provider. (**UI-32**; **UC-68**, Extensions 1b and 1c.)
   - Two Conversations in one Project, each with a Worktree: a file written in one is in neither the other nor the Project. (**UL-8: Worktree**, definition.)
   - In `test/emacs-as-harness-test.el`, beside the row that refuses a Tool that edits: in a Conversation with a Worktree the same Tool is called with the Worktree as its root, and one of the effect `runs` is refused. (**BR-22**, Example 3; **BR-49**, Rule.)

10. Try it once in a terminal Emacs with a HOME of its own, on a throwaway repository with a changed file: start one with the command, ask about that file, and look at the Worktree with dired and at both `git status`. (**UC-68**, Main success scenario steps 1 and 2.)

11. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-68: Change a project in a Worktree**.)
