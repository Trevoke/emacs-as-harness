---
reviewed: false
---

# User stories

The record keeper, on 2026-12-31: "can we please stop using real external systems everywhere and use mocks intelligently instead", and "maybe we have *one* acceptance test that does LLM calls, git worktrees, etc., and everything else works with mock". Shown what that gives up, they settled on four acceptance tests. Tasks 1 and 2 of story 1 are carried out, and 3 and 4 planned; each later task gets its plan once the one before is carried out.

Sizes: S changes words or one place, M a few functions and their tests, L would be split.

## Where the time goes

Without the real model, `elk test-4x` runs 969 tests in 262 seconds. It took 418 before e-unit looked up the line of each assertion alone (its commit d802ec7).

Every test was measured on 2026-12-31. The tests' own seconds add up to 757, shared among four processes. Of these 431 are waiting, and 266 are work of the processor in Emacs.

| Touched | Tests | Seconds | Waited |
|---|---|---|---|
| bubblewrap | 83 | 197 | 117 |
| Git | 260 | 172 | 52 |
| the Python server | 107 | 159 | 144 |
| the Python server and Git | 10 | 67 | 64 |
| an Emacs of its own | 15 | 29 | 10 |
| real files alone | 278 | 92 | 25 |
| nothing outside | 198 | 36 | 16 |
| other | 18 | 7 | 4 |

- 757 seconds shared evenly among four are 189, and the run takes 262. Where the other 73 go is not known: loading takes about 2, so one process may end late, or the four may slow each other. Task 2 has each process say how long it took: see below.
- **To start a program is not dear, to wait for one is.** 130 tests call Git once or twice, 151 calls in all, which is less than a second: taking those out has no task of its own.
- Eleven tests make 20,720 of the 37,209 calls of Git, and take 101 seconds.

**After task 2**, `elk test-4x` takes 185 seconds. Its four processes end after 172, 184, 119, and 122: 597 in all, which are 149 each where shared evenly. The tests are dealt out in turn, whatever they take, and so two processes wait a minute for the others. Dealing them out by the time they took would save up to 35 seconds now, and less with each task below.

Seconds saved are given below as the sum over the four processes. A quarter of it is what the run gains, where the tests are shared out evenly.

## Which double is for what

None is required for its own sake. What makes the tests fast is that the real thing is not started or waited for: `with-stub`, `with-fake`, and the shared doubles do that. `with-spy` and `with-mock` do it too, but are for where a record demands the call itself, as that no command is started or a message is sent once.

## The shared file: test/doubles.el

Loaded with `(require 'doubles)`. Every name begins with `doubles-`.

| Double | Stands in for | In a test | Comes with |
|---|---|---|---|
| the provider | `make-network-process`, beneath our own HTTP client, which stays real | `(doubles-with-provider (list RESPONSE …) BODY)`, then `(doubles-requests)` | task 2 |
| the clock | `float-time`, `timer-set-time`, and the list of timers | `(doubles-with-clock BODY)`, `(doubles-advance 60)` | task 2 |
| Git | `emacs-as-harness--run-git`, on which every waited-for call rests | `(doubles-with-git "RECORDING" BODY)` | task 10 |
| a program: a confined command, the separate Emacs, grep, Git not waited for | `make-process` | `(doubles-with-programs BODY)`, `(doubles-output PROCESS TEXT)`, `(doubles-end PROCESS 0)` | task 11 |

Outside it stay: a stand-in that one test file alone needs, for which e-unit's own macros do in a line; assertions; anything that waits; a Git that works out merges by itself; and a file system. For files, mock-fs is used where a text is written or read, and nothing more. 49 places of the harness bind `file-name-handler-alist` to nil and do not reach it: those tests keep a small folder under the temporary directory, 0.5 to 2 ms a file.

### Git, by recorded answers

Since 2027-01-01 a table of answers by command stands in place of the recordings; epic-12-story-3-task-10.md says why, and what the comparison with Git then is.

A recording is a list, in a file under test/recorded/, of what was passed to Git, its status, what it said, and the files it wrote, with folders, session_ids, and object ids given names. In the double each call must be the next one recorded for those arguments; one that is not recorded fails the test and names the arguments. So a test holds what our functions pass to Git and what they do with the answer. The same test, run with recording turned on, runs the real Git and writes the file. This was not tried yet: task 10 begins with a trial on two tests, and stops for a word with the foreman where a recording cannot be read by a person.

### Where stand-ins go in

| Outside | Our function |
|---|---|
| a message to the model | `emacs-as-harness--raw-api-request`, emacs-as-harness.el:2123 |
| HTTP | `emacs-as-harness--http-request`, emacs-as-harness.el:1711; `make-network-process` at 1779 |
| Git, waited for | `emacs-as-harness--run-git`, emacs-as-harness.el:2254; `emacs-as-harness--git`, 2289, rests on it |
| Git, past that seam | `call-process`, emacs-as-harness-diff.el:44; `vc-git--cmds-in-progress`, emacs-as-harness-review.el:656 and emacs-as-harness-tools.el:2169; `vc-responsible-backend`, emacs-as-harness.el:2213 and emacs-as-harness-tools.el:351 |
| a Snapshot | `emacs-as-harness--save-snapshot`, emacs-as-harness.el:2831 |
| a missing pack | `emacs-as-harness--bring`, emacs-as-harness.el:2693 |
| a Worktree | `emacs-as-harness--make-worktree`, emacs-as-harness.el:3314 |
| a program under bubblewrap | `emacs-as-harness--start-confined`, emacs-as-harness-tools.el:2345 |
| trying an Extension | `emacs-as-harness--try-extension`, emacs-as-harness-tools.el |
| grep | `emacs-as-harness--grep`, emacs-as-harness-tools.el:431 |
| find | `emacs-as-harness--refuse-pipes`, emacs-as-harness.el:2478; emacs-as-harness-review.el:372 |
| time | `float-time` and `run-at-time`, in the code itself |

No seam is missing so far, and no production code changes for the doubles.

## User story 1: The provider and the clock are doubles

Every message is quicker to write, and no test of a Conversation waits for a server or for time.

| Task | Size | Tests | Their seconds | Saves |
|---|---|---|---|---|
| 1. `emacs-as-harness--unicode` compiles its regular expression only where it is needed. epic-12-story-1-task-1.md | S | all that write a message | | 24 at least |
| 2. test/doubles.el with the provider and the clock, and the tests that go through `start-test--call-after-turns`; mock-fs from its own repository, and the notes. epic-12-story-1-task-2.md. **Epic 11 goes on after this one.** | M | 47, of which 38 moved | 55, of which the 38 took 26.5 | 24 |
| 3. The nine tests that task 2 left on the server, since they need part of a response, a status, or TLS; the 29 others of raw-api-start-test.el with it; and one of the views. epic-12-story-1-task-3.md | M, two commits | 39 | 108 | 103 |
| 4. A connection dropped while its host is looked up is closed; and the tests of raw-api-request-test.el with the Python server or a socket, but for the 7 of certificates. epic-12-story-1-task-4.md | M, three commits | 36 | 58 | 57 |
| 5. Time that is waited out elsewhere, on the clock: the limit of a Tool, questions that count no time, and `start-test--wait`, ten waits of 10 ms where nothing but a due timer is waited for | S | about 30 | 41 of waiting | 35 |

`start-test--wait` takes 0.1 second and is called 329 times, 40 seconds in all; tasks 2 and 3 take away most of them.

Task 2 was planned to save 65 of 70 seconds and saved 24 of 55. The tests ran quicker than when they were first measured, and the nine that stayed on the server hold 28.5 of the 55. What they save comes with task 3.

## User story 2: Four tests show that the whole works

They come before any test loses the real thing. They save nothing.

6. test/acceptance.el, the task `acceptance` in the Elkfile, and the tests that quit, kill or unload a real Emacs moved in. S. Then 6a, acceptance-a-conversation-from-its-first-message-to-its-merge. M.
7. acceptance-an-extension-is-tried-apart-and-then-loaded. S.
8. acceptance-a-key-goes-only-to-a-server-emacs-trusts; the 7 tests of certificates then go on the provider's double, where a record asks something of our own code. S.
9. acceptance-a-merge-is-whole-where-emacs-is-killed. S.

## User story 3: Nothing else uses the outside

Task 10 begins with a commit of its own in which test/provider-end-to-end-test.el goes, once `elk acceptance` has passed a few times.

| Task | Size | Tests | Their seconds | Saves |
|---|---|---|---|---|
| 10. The double for Git, and the review and the merge | M, two commits | 48 | 93 | 88 |
| 11. The double for programs, and trying an Extension | M | 48 | 83 | 78 |
| 12. Commands | M | 33 | 69 | 65 |
| 13. Worktrees, Snapshots, and forks | M, two commits | 57 | 65 | 59 |
| 14. Git, grep, and a separate Emacs in emacs-as-harness-test.el | M | 63 | 32 | 26 |
| 15. The tests that work long: the five below | S | 5 | 41 of work | 15 |
| 16. What another test checks already is taken out | S | up to 8 | | little |

- Tasks 10 to 14 save what is left once a test takes 0.1 second; this is an assumption until task 10 has shown it.
- Task 4: `raw-api-request-tells-provider-cannot-be-reached` failed now and then with "the request leaves no process", once in a whole run and in 2 of about 34 runs alone. It is a fault of the package: a connection dropped while its host is looked up stays in Emacs for good where the name is not found, since Emacs tells no sentinel of that. The test met it where the lookup took longer than its limit of 1 second. epic-12-story-1-task-4.md has the mend as a step of its own.
- Task 15: `views-leave-each-place-on-its-own-text-as-a-question-comes-above-it` works 16 seconds, `raw-api-start-reads-a-text-as-it-was` 11, `raw-api-request-takes-a-response-in-pieces-for-whole-from-its-finish-reason` 5, `raw-api-transcript-texts-come-back-as-written-and-forked` 5, and `raw-api-request-reads-pieces-split-at-any-byte` 3. Task 1 takes about 7 off the second, and 1 or 2 off the first. They go through many cases: which cases a record asks for is looked at, not only the time.
- Task 16 shows the record keeper this list first. Read: `raw-api-start-gives-notice-of-each-end` is nearly all in `raw-api-start-gives-no-notice-where-the-view-is-selected`. Likely, and to be read: `list-reads-a-long-run-of-blanks-at-once` with the test of the views on working out the first line; `emacs-as-harness-user-source-state-unchanged` with `emacs-as-harness-canonical-transcript-writer`.
- Task 16, read as tasks 3 and 4 were planned. All but held by another: `raw-api-request-gives-null-content` in `raw-api-request-reads-what-a-response-may-leave-out`; `raw-api-request-follows-no-redirect` in `raw-api-request-takes-no-key-where-a-redirect-leads`; `raw-api-start-leaves-a-key-the-provider-repeats-out-of-the-reason` in `raw-api-start-shows-no-key-the-providers-message-repeats`, but for the header that is sent; the first part of `raw-api-request-uses-no-proxy` in `raw-api-request-takes-no-key-to-a-proxy`; and `raw-api-request-connects-again-where-connection-never-opens` in `raw-api-request-sends-the-key-once-where-connection-never-opens`, once that one is on the double. On the double they cost next to nothing, so taking them out saves reading, not time. `raw-api-request-ends-once` and `raw-api-request-drops-reply-after-time-limit` are not the same: in one the limit passes after the answer, in the other the answer comes after the limit.

**The goal: 45 seconds for `elk test-4x`**, the acceptance tests left out, and under 0.1 second for most tests. The savings add up to about 575 of 757 seconds; what is left, about 182, is 46 in each of four processes where they are shared evenly. An earlier goal of 15 seconds rested on nineteen tests of one kind and does not hold: what is left is the harness's and the tests' own work.

A test moved to a double keeps its citation and what it asserts of our code. *Do* see it fail once with the code it guards broken: a test that asserts what the double was told to say checks the double.

## The acceptance tests

They are new, and in test/acceptance.el, a name that neither `elk test` nor `elk test-4x` picks up. e-unit keeps `:tags` and does nothing with them, so a tag alone would not hold them out; they have `:tags (acceptance)` for their reader. `elk acceptance` runs them, and says so and fails where the model's endpoint, Git, bwrap, or Python is not there.

**acceptance-a-conversation-from-its-first-message-to-its-merge.** In a repository made for it, whose settings name a hook and a clean filter that is a script of the Project, with a file of the user's changed and not committed:

1. A Conversation that can edit is started with a real model, reads a file, edits it, and runs a command.
2. The answer has a Snapshot. The transcript is read back from the disk, and the Conversation resumed.
3. The test itself then has the harness carry out a script of the repository as a command. The script tries to write beside the Worktree, to read a file of the user's, the environment, and the Project's settings, and to reach the network; it changes the filter to write into the Project, and leaves a program running. What it tries is tried outside too, where it succeeds.
4. A further answer, and its Snapshot, with the changed filter. The hook and the filter have written nothing outside, and nothing is left running.
5. The Conversation is forked at the first answer, and the fork has the files of that answer.
6. The review shows the changes. A merge is given up part way, since a folder of the Project cannot be written, and one meets a conflict with the user's own change: each time the Project is as it was. Then it goes through, as one commit, with the user's uncommitted change still there.
7. Removing the fork's Worktree asks first, and then takes it away.

The model is needed for steps 1 and 4 alone, and is asked for things a small model does. Step 3 does not go through it, since no model can be relied on to misbehave as told.

**acceptance-an-extension-is-tried-apart-and-then-loaded.** By itself, since it is another workflow with a confinement of its own, and needs no model. The separate Emacs reaches nothing outside and changes nothing in this one; one that redefines a function has it named; then it is loaded.

**acceptance-a-key-goes-only-to-a-server-emacs-trusts.** By itself, since the model of the first may be reached without TLS, and a good server cannot show a bad certificate. It keeps test/raw_api_server.py.

**acceptance-a-merge-is-whole-where-emacs-is-killed.** By itself, since it ends its own Emacs, and a merge writes in the user's own Project.

Beside them, and not in the everyday tests, run the checks that keep the doubles true: one list of answers through the provider's double and through a real socket; one list of programs through `doubles-with-programs` and `/bin/sh`; and the recordings of Git, made anew and compared.

**The tests that quit, kill or unload a real Emacs move in with them, as they are.** The record keeper agreed on 2027-01-01. Task 6, which makes test/acceptance.el, moves them: `list-unloaded-follows-nothing`, `list-unloaded-leaves-no-list-behind`, `views-unloaded-follows-nothing`, `emacs-as-harness-unload-takes-advice-away`, `raw-api-request-ends-where-harness-is-unloaded`, `raw-api-request-drops-a-tools-operation-where-harness-is-unloaded`, `raw-api-start-keeps-what-came-as-emacs-is-quit`, and, where its script is read to quit its Emacs, `emacs-as-harness-keeps-in-the-directory-emacs-uses`. `emacs-as-harness-merge-is-whole-where-emacs-is-killed` is the fourth acceptance test already.

Who runs `elk acceptance`: the builder, for a task whose plan says so, because it changes the HTTP client, what is passed to Git, or what is passed to bubblewrap; the foreman, as each user story is closed and before a version is given to the user. The reviewer runs the everyday tests, and is given the acceptance tests' last output.

## What is given up

The record keeper decided this on 2026-12-31. These claims were held against the real thing by 152 tests, grouped by their names and citations, and by reading some of their bodies. A double shows only that we pass what we passed when it was recorded, and what our code does with the answer. "Step" is a step of the first acceptance test: it holds the claim once, in one plain case.

| Claims | Tests | Held from now on by |
|---|---|---|
| **Security** | **28** | |
| A command reaches nothing outside: files, network, environment, Git settings with their tokens | 4 | step 3 |
| The Project's filters run confined, also once a command changed them | 7 | steps 3 and 4; let go: git-lfs's store, process filters |
| Git runs no hook, and nothing a model's repository names | 3 | step 4 for the hook; let go: a repository made to fetch |
| A stopped command or try leaves nothing running | 3 | step 4 for the command |
| The separate Emacs reaches nothing outside | 4 | the second acceptance test |
| Certificates, and no key to a server not trusted | 7 | the third acceptance test |
| **The user's work** | **48** | |
| A merge changes nothing but by its one commit, also when refused, in conflict, given up, or cut short | 19 | step 6, and the fourth acceptance test; let go: submodules, sparse checkouts, attributes, renames |
| No Worktree with unmerged work is removed unasked | 6 | step 7; let go: locked Worktrees, folders that cannot be written |
| A Worktree starts with the files as they are, and leaves the repository alone | 8 | step 1; let go: linked Worktrees, submodules, sparse checkouts |
| A Snapshot has the right files, and changes nothing of the user's | 7 | step 2; let go: large files, repositories in the Worktree |
| A fork has the files of its answer | 8 | step 5; let go the rest |
| **That it works** | **76** | |
| The review shows what changed | 13 | step 6 |
| Filters that give other text confined are found; a slow one is ended | 9 | let go |
| A command can read what it needs | 7 | step 1; let go the rest |
| Which files are the Project's, by Git | 13 | let go |
| grep finds the lines, and takes the expressions the model writes | 9 | let go |
| What an Extension redefines is found in the separate Emacs, and its errors told | 18 | the second acceptance test, one case |
| A real model's answers are understood | 7 | step 1; let go: two requests at once, the choice from the list, a chart, a Buffer |

What is let go loses its real test. What our own code does in those cases is still tested on a double, where a record asks for it: that a large file is left out, or that a repository in the Worktree is named in the review. Nothing here would notice a new version of Git that behaves otherwise in a case let go.

## Not a task yet: the settings of filters read at every call of Git

`emacs-as-harness--call-with-git` empties the Project's filters for a call in a Worktree. To know their names it runs `git config` before each: 1514 calls in `emacs-as-harness-merge-refused-changes-nothing`, 556 of them for this. With the answer kept for the whole of a test, which is not safe and was done to see the most there is to gain, three tests took 6.2, 3.3, and 4.0 seconds in place of 7.6, 4.2, and 6.2.

What can change the names between two calls:

- The user, or another program, at any time: `git lfs install`, `git config`.
- A model's command cannot write the Project's settings (**IO-95: What a Confined command can see**, Each field: repository). But where those settings include a file that lies in the Worktree, what a command writes there counts: run with Git, `include.path` naming such a file gave its filter at the next call.
- A change of branch, where the settings have `includeIf.onbranch`: run with Git, the filter was there once the branch was checked out.
- The environment, which an Extension or the user can change in Emacs.

A filter not known of is one that Git runs unconfined on a Worktree's files. **BR-80: A Project's Git filters run confined on a Worktree's files**, Rule, forbids that, and says nothing of how old an answer may be. Today it is as old as the start of one program, some milliseconds. So the records do not settle it.

**To do:** the record keeper decides. Recommended: leave it as it is. Once task 10 is carried out no everyday test runs these calls, so the tests gain nothing by it, and the user's wait for a review or a removal has not been measured. Were that found slow, the most to ask for is an answer kept within one look that only reads, a review or what a removal would lose, from its start until Emacs first waits; and never for a Snapshot, a merge, or a Worktree being made.

## Byte-compiled files

Recommended: no. The harness and its tests load from source in 2 seconds. From source every stand-in is seen; compiled, one for `insert`, `point`, or a `defsubst` is not, and two tests are known to fail (Test doubles in Emacs Lisp, Where a stand-in is not seen; How to write tests here, A test that holds only where the harness is not byte-compiled). It is worth a second look once story 3 is done, since what is left then is work of the processor.
