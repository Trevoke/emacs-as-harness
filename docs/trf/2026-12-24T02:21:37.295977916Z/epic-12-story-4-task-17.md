---
carried-out: 47f31ff
reviewed: 47f31ff
---

The 14 tests of test/acceptance.el move, unchanged, into test/use-cases/ and test/integrations/. `elk acceptance` runs the first folder, and a new `elk integrations` the second.

## What was looked at first

AGENTS.md, "How we test"; epic-12-by-use-case.md; the Elkfile; how e-unit finds files, in `e-unit-run-directory`, `e-unit-run-pattern`, and `e-unit-run-file`; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.

**What was tried**, on a copy of c4db00c on 2027-01-01: steps 1 to 3 but for the comments of step 1, and the checks of step 4 as its table says. Step 5 was not.

## Steps

One commit. No file of the package changes, and no test, helper, or name in one.

1. Four files take the place of test/acceptance.el, which goes. Each form moves with the comment lines above it, in the order they have now.

   | File | Tests | Helpers, `acceptance-…` |
   |---|---|---|
   | test/real-systems.el, which provides `real-systems` | none | those used by more than one of the others: `step`, `bytes`, `call-with-sessions`, `events`, `filter`, `wait`, `git`, `write`, `review`, `merge`, `call-with-worktree` |
   | test/use-cases/change-a-project-in-a-worktree.el | `acceptance-a-conversation-from-its-first-message-to-its-merge` | all not named in the other rows |
   | test/integrations/git.el | `doubles-git-answers-as-git-does`, `emacs-as-harness-remove-names-what-nothing-else-holds`, `…-remove-counts-from-the-last-merge`, `…-remove-finds-what-git-put-aside` | `project-files`, `worktree-calls`, `named`, `calls-on-git`, `calls-on-the-double`, `to-merge`, `commit`, `git-fails`, `refused`, `assert-same-removal`, `timed-git`, `removed`, `gone` |
   | test/integrations/emacs.el | `list-unloaded-follows-nothing`, `list-unloaded-leaves-no-list-behind`, `views-unloaded-follows-nothing`, `emacs-as-harness-unload-takes-advice-away`, `emacs-as-harness-keeps-in-the-directory-emacs-uses`, `raw-api-request-ends-where-harness-is-unloaded`, `raw-api-request-drops-a-tools-operation-where-harness-is-unloaded`, `raw-api-start-keeps-what-came-as-emacs-is-quit`, `emacs-as-harness-merge-is-whole-where-emacs-is-killed` | `messages`, `after-the-first`, `quit-script` |

   - *Do* give no file of the two folders a name that ends in `-test.el`: `elk test` would run it.
   - test/real-systems.el requires what test/acceptance.el does, but for e-unit. The three others require cl-lib and e-unit, call `e-unit-initialize`, and then require real-systems. test/ is on the load path already.
   - Four comments quote words that AGENTS.md no longer has: the two at the head, and one above each of `acceptance-a-conversation-…` and `doubles-git-answers-as-git-does`. Each file gets one at its head instead: "There is one for each use case, or close to it" or "There is one set for each outside system we work with, such as Git."
   - The head of change-a-project-in-a-worktree.el also cites the use cases its one story walks through: UC-90, UC-36, UC-110, UC-97, UC-116, and UC-94, each by its name.
   - The tests keep `:tags (acceptance)`, which nothing reads.

2. The Elkfile. What runs the tests stays: the throwaway home, the time limit, and the clean-up.
   - `--missing` takes the names of the variables that are needed.
   - `--start-acceptance` takes the kind, "acceptance" or "integration", and the list of files. Its Emacs runs each file with `e-unit-run-file`, and adds up the results for its one line "ran N".
   - `--run-acceptance` takes the kind and the folder. Its files are all that end in `.el` and begin with neither `.` nor `#`, which Emacs's lock and auto-save files do. The tests it expects are counted in all of them. The kind stands in each message, and in the name of the run's folder.
   - One new function looks for what is missing and then runs, and both tasks call it: `acceptance` with "test/use-cases/" and the two variables, `integrations` with "test/integrations/" and none.
   - `elk test` and `elk test-4x` stay as they are.

3. See that nothing was lost: the lines of the four files that are not empty, sorted, are those of test/acceptance.el, but for the heads and the comments of step 1. `git diff --color-moved` shows the rest as moved.

4. The checks. Nothing of these is kept.

   | Check | In the trial |
   |---|---|
   | `elk integrations`, without the endpoint and the model | 13 tests passed, 29 seconds |
   | `elk acceptance`, with both | 1 test passed, 16 seconds |
   | `elk acceptance`, without them | names both, starts nothing, exit status 1 |
   | `elk test-4x` | 1063 of 1063, as before |
   | `elk test` | 1063 passed, 187 seconds, none of the two folders |
   | a file in test/integrations/ with a test that fails | "elk: integration tests failed", 1 |
   | one with a `deftest` in `(when nil …)` | "ran 1 of the 2 integration tests", 1 |
   | one that signals an error as it is loaded | "ended on its own … without its "ran N" line", 1 |
   | no file there | "no integration test ran", 1 |
   | `elk integrations` ended by SIGTERM part way | its folder is gone, 1 |

5. The words that name what moved:
   - Local Emacs test tool notes, "The acceptance tests are run by =elk acceptance=": both tasks, their folders, what each needs, and the seconds of each. The heading stays, since the Elkfile cites it. In "A real server for the end-to-end tests", nothing changes.
   - How to write tests here, "The doubles of the provider and the clock": the comparison with Git runs with `elk integrations`. And one lesson: where a test goes is in AGENTS.md, and a file of the two folders does not end in `-test.el`.
   - Test doubles in Emacs Lisp, "What follows for our tests", 5 and 6, and "What no double shows": the comparison runs with `elk integrations`; what "four acceptance tests" were to hold is held by the acceptance tests and the integration tests.
   - The plans already written stay as they are.

## What is lost

`elk acceptance` alone no longer compares the double for Git with Git. A task whose plan says to run it for that is to run `elk integrations`.
