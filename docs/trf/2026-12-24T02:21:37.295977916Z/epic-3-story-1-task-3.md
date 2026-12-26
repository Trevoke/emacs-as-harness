---
carried-out: 168d9ba
---

What the review of b651638 and fae1be8 found. It comes after task 2. Trials: scratchpad rev-e3t1/lab. The tests follow `docs/knowledge-base/writing-tests.org`.

1. Git's hooks that its configuration names (`hook.NAME.event`) run in the harness's calls: turn them off with `hook.EVENT.enabled=false`, for the events post-checkout, reference-transaction, and post-index-change, beside `core.hooksPath`. The merge adds its own events. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision, "with Git's hooks turned off".)
2. `GIT_OPTIONAL_LOCKS=0` in those calls, so that a submodule's index stays as it is. (**UC-90: Change a project in a Worktree**, Minimal guarantee; **BR-18: Saving a Snapshot changes nothing the user has**, Rule.)
3. `worktree.useRelativePaths=false` in them, so that the repository's configuration stays as it is. (**UC-90**, Minimal guarantee.)
4. `add -A --sparse`, for a stray file outside the folders of a sparse checkout. (**UC-90**, Main success scenario step 1.)
5. A view that keys waiting in the queue kept from being drawn does not count as seen: `post-command-hook` notes `input-pending-p`, and the next key then looks at nothing. (**UI-116: The question before the running Emacs is changed**, "once both its start and its end have been in sight".)
6. Take the branch for batch Emacs out of `emacs-as-harness-views--in-sight-p`, and have the test helper stand in for `pos-visible-in-window-p`, its argument for lines partly in sight too. (**UI-116**, the same words.)
7. Rows in tests that are there, each of which fails with the behaviour broken: a tracked file that .gitignore names is in the Worktree; a linked worktree as the Project; the temporary index is gone afterwards; Git's warnings around an id; the start of a second question not yet in sight; keys that wait after a press that only scrolled. (**UC-90**, Main success scenario step 1; **UI-116**.)
8. Cite the records, and run `elk test` and `elk test-4x`. (**UC-90: Change a project in a Worktree**.)
