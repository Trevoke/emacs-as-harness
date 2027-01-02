---
carried-out: 6cfc423
---

The tests of `run_command` go on the double for programs. What only the real bubblewrap shows goes to test/integrations/bubblewrap.el, and with it steps 4 and 9 of the story in test/use-cases/. The everyday tests get about 7 seconds shorter. No file of the package changes. The 14 tests of Git's filters are task 22.

## What was looked at first

AGENTS.md, "How we test"; epic-12-by-use-case.md; epic-12-story-3-task-11.md, and its double as it is at c5d2d82; Confined commands and a separate Emacs; How to write tests here, "What a test of a confined program can be fooled by"; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.

**What was tried**, on a copy of 5cf5432 on 2027-01-02: six everyday tests on both doubles, the six tests of bubblewrap.el, and 31 breaks, before and after. Both files were run once more on c5d2d82: only the rows with `(signal N)` failed, which the double no longer has. Not tried: what the table marks so; the story without its two steps; `elk test`, `elk test-4x`, `elk integrations`, and `elk acceptance`.

## The tests and their seconds

emacs-as-harness-command-test.el takes 43 seconds: the filters about 34, the other 19 tests 8.3. Letters are the tests of bubblewrap.el, in step 2.

| Test, `emacs-as-harness-command-…` | Now | Where it goes |
|---|---|---|
| `gives-its-status-and-output` | 0.23 | double: the table of ends |
| `is-not-ended-at-the-provider-time-limit` | 2.10 | a row of it |
| `says-where-confinement-may-be-why` | 0.41 | rows of it; the real words in F |
| `is-not-run-where-bwrap-cannot-confine` | 0.09 | a row of it; that nothing ran, in D |
| `keeps-both-ends-of-much-output` | 0.18 | double |
| `shows-its-end-and-holds-nobody-up` | 0.23 | double |
| `stopped-leaves-nothing-running` | 1.26 | double: what is answered, the events, and that no second command runs; the processes in B |
| `stopped-keeps-what-emacs-had-not-read` | 0.21 | B: only a real pipe holds what was not read. Its second case, a command already ended, was not tried |
| `has-what-the-settings-name` | 0.36 | double, by `:options`; that it works, in A |
| `changes-the-worktree-alone` | 0.13 | A; the one `--bind`, on the double |
| `reaches-nothing-outside` | 0.46 | A |
| `finds-no-settings-and-reads-the-repository` | 0.64 | A, its variants in one repository |
| `reads-no-settings-in-a-folder-that-cannot-be-listed` | 0.11 | A |
| `reads-the-files-as-the-repository-has-them` | 0.12 | A |
| `reads-what-the-repository-borrows` | 0.15 | A |
| `runs-despite-what-cannot-be-shown` | 0.14 | the null character: everyday, and no program starts; /home readable: D; hooks that cannot be opened: D, not tried |
| `visiting-a-file-of-a-worktree-runs-no-filter` | 0.31 | C, with step 9 of the story |
| `made-pipe-holds-nobody-up` | 0.77 | stays: it starts no bubblewrap. Task 27 |
| `look-for-pipes-costs-nothing-where-git-cannot-wait` | 0.52 | the same |
| `emacs-as-harness-try-has-commands-of-the-extensions-see-the-harness`, in try-test.el | 0.7 | E; which Project is given the libraries, on the double |

| | Now | Then |
|---|---|---|
| the 18 tests that move | 7.7 | 0.7 on the doubles (trial) |
| bubblewrap.el | | 3.3 to 5.7, beside other work (trial) |
| the story, without steps 4 and 9 | 16 | 13 (a guess) |

## What the double lacks for commands

- Three rows of Git in `doubles-git-worktree`, which `--start-confined`'s callers ask for: `rev-parse --path-format=absolute --git-common-dir`, `count-objects -v`, and `config -f`.
- `make-pipe-process` is called without `:buffer nil`, both for a program and in `doubles--connect`. Emacs then makes a Buffer of the process's name, which stays, and which the model is told of among the open Buffers.
- It does not judge what a command binds. A test about that reads `:options`.
- It cannot show output that Emacs has not read yet. That is why B is real.

## Steps

Two commits: steps 1 to 4, then 5 to 7. The real thing is there before an everyday test goes.

1. test/real-systems.el gets `acceptance-working-in` from the story, unchanged, and the recorder that `separate-emacs-try` puts around `emacs-as-harness--start-confined`, which F needs too.

2. test/integrations/bubblewrap.el, six tests. Each goes through `emacs-as-harness--carry-out` in a Worktree of `acceptance-call-with-worktree`.
   - **A, `bubblewrap-a-command-has-what-it-needs-and-reaches-nothing-else`.** One probe script, run inside and then outside, in one repository that has everything at once. (**IO-95: What a Confined command can see**, Each field; **UC-36: Let a model run a project's commands**, Minimal guarantee; **BR-26: Commands run only in a Worktree**, Rule; **DD-24: Command settings**.)
     - The repository: SHA-256, `core.autocrlf`, `extensions.worktreeConfig`; a token in each of eight files of settings; a folder of .git/modules that cannot be listed; a hook; objects borrowed by way of a second repository; a link to the Project in a folder made readable.
     - Inside it does its work: the log, a clean status, a diff, a file made, the readable folder, the variable named, a server of its own at localhost, and an empty HOME. It reaches none of what it tries. Outside, each of the 21 tries succeeds.
     - *Do* commit the file for `core.autocrlf` with LF, write it in the Worktree with CRLF, and `git add` it there. With CRLF committed, Git converts nothing, and the break passed.
   - **B, `bubblewrap-a-command-that-is-ended-leaves-nothing-running`.** (**BR-27: A stopped command leaves nothing running**, Rule and Examples 1 and 2.) A program with a session of its own. Ended by the limit, which passes on the double clock, and by the user, while Emacs has read nothing: both give "exit stopped" and "begun". Processes are there before, and none after.
     - No limit is made short. Today the story sets 0.5 seconds, which a busy computer reaches before the program's first word.
   - **C, `bubblewrap-emacs-runs-nothing-a-command-planted`.** (**BR-80: A Project's Git filters run confined on a Worktree's files**, Rule and Example 9; **BR-77: No command runs unconfined without the user's approval**, Rule; **BR-74: A file in a Worktree belongs to the Project the Worktree is of**, Rule.) A command changes the Project's filter and makes a repository with `core.fsmonitor` in zdir. Emacs visits, reverts, and saves a file of each, lists the Project's files, and compares the one in zdir; also with the filter named in `GIT_CONFIG_PARAMETERS`. Nothing runs. Git alone then runs both.
     - *Do not* compare the filtered file with `vc-diff`: that is the user's command, and by BR-80 it does run the filter.
   - **D, `bubblewrap-no-command-runs-where-it-cannot-confine`.** With a path to bind that is not there, the error is bubblewrap's and nothing has run. (**IO-104: Arguments and results of run_command**, Each field: error.) In the same Worktree: /home readable, and hooks of mode 0. (IO-95, Each field: home and repository.)
   - **E, `bubblewrap-a-command-of-the-extensions-loads-the-harness`.** In the Extensions' Project a command loads the harness and cannot write to it; in another Project it cannot load it. (IO-95, Each field: readable and variables.) The old test also loads an Extension, eah-d: that stays, and was not tried.
   - **F, `doubles-programs-answer-as-commands-do`.** Ten commands, each real and on the double. Compared are all that was printed, each status and event, and the result. They are: both streams and status 3; the input's end; killed by itself; bytes that are no text, and a character cut in two; no such program; a read-only file; signal 9 to process 1; "bwrap: …" with status 2; 30000 lines; and the time limit. All ten were the same.
     - *Do* wait for what was printed before the limit passes on the double clock.

3. The story, test/use-cases/change-a-project-in-a-worktree.el. Steps 4 and 9 go, with `acceptance-script`, `acceptance-ended`, `acceptance-planted`, and the four constants only they use. (Epic-12-by-use-case.md, task 21.)
   - probe.sh and leave.py go from its repository too.
   - Step 5 rests on the filter that step 4's script changed. Until task 22 it writes that up.sh itself, with `acceptance-write`. (BR-80, Example 2.)

4. Make the breaks below against the old tests and bubblewrap.el.

5. test/doubles.el: the three rows, and `:buffer nil` twice. In doubles-test.el one assertion, seen to fail first: no Buffer is left.

6. emacs-as-harness-command-test.el, above the look for bwrap, on `doubles-call-with-worktree` and `doubles-with-programs`. Names that fit stay.
   - The ends, one table: both streams and a status; 137; bytes that are no text; a character cut in two; the line on confinement, where it is due, where the status is 0, and where the words are others; "bwrap: …" with status 1, and with 2; a command slower than the provider's limit; the time limit. (IO-104, Each field: status, output, and error, and the paragraph on the writer; **BR-44: A Tool's operation ends once, and in time**, Rule; UC-36, Extension 2a.) *Do* set a small limit: the clock takes 0.75 seconds to pass 600.
   - Both ends of much output, with a limit of 100. (IO-104, Each field: output; DD-24.)
   - What is passed on, by `:options`: one `--bind`, the Worktree; .git of both, the settings, and the readable folder to be read; the variable of Emacs, not of the Buffer; the harness's libraries in the Extensions' Project alone. (IO-95, Format and Each field.)
   - Stopped: the events, "exit stopped" with what was printed, and the second request answered though it never ran. (UC-36, Extension 2b; **BR-54: Every Tool call has an answer before the model is sent more**, Example 2; **IO-133: The events an Extension can follow**.)
   - Its line shows its end, and another Conversation is answered meanwhile. (**UI-173: The view of one Conversation**, case 2.)
   - The null character. (IO-104, Each field: command.)

7. Compare the 18 old tests with what took their place, assertion by assertion; tell the foreman any that has none. Then they go, and the breaks are made again. The look for bwrap, and the Elkfile's, stay for the filters until task 22. How to write tests here: the lessons marked *do* above. `elk test`, `elk test-4x`, `elk integrations`, `elk acceptance`.

## The breaks

In emacs-as-harness-tools.el; the results are the trial's. A to F are the tests of bubblewrap.el. A break that changes the first options fails every test on the double, so those are left out.

| Break | Before | After |
|---|---|---|
| no time limit | `stopped-leaves` | ends, B, F |
| the provider's limit for the command's | `stopped-leaves` | ends, B, F |
| ended late, not said | `stopped-leaves` | ends, B |
| a stopped command not ended | `stopped-leaves` | stopped, B |
| a stop by the user not heard | `stopped-leaves`, `stopped-keeps` | stopped, B |
| what was not read is dropped | `stopped-keeps` | B |
| the input never closed | `gives-its-status`, `stopped-leaves` | every test on the double, F |
| output read as Latin-1 | `gives-its-status` | ends |
| the bytes left out counted wrong | `keeps-both-ends` | much output, F |
| the line on confinement also at status 0 | `says-where`, `changes-the-worktree` | ends |
| bubblewrap's own words not known | `is-not-run` | ends, D |
| a null character let through | `runs-despite` | null character |
| the Project shown | `reaches-nothing` | options, A, F |
| the Worktree's .git can be written | `reaches-nothing` | options, A, F |
| the repository can be written | `changes-the-worktree`, `says-where` | options, A |
| settings shown | `finds-no-settings`, `reads-the-files` | options, A |
| settings shown by way of a link | `finds-no-settings` | A |
| folders that cannot be listed, and hooks, not covered | `finds-no-settings`, `reads-no-settings` | A |
| `extensions.` left out of the settings | `finds-no-settings` | A |
| `core.autocrlf` left out of them | `reads-the-files` | A |
| borrowed objects not shown | `reads-what` | A |
| the Buffer's variables passed on | `has-what` | options |
| no hosts file | `has-what` | A |
| HOME not made anew under /home | `runs-despite` | D |
| the harness's libraries never given, or always | `see-the-harness` | options, E |
| nothing put around Emacs's version control | `visiting-a-file` | C |

Two more fail nothing, before or after, and this task adds no test for them: the temporary folder of a command not deleted, and 128 not added where bubblewrap itself ends by a signal.

## What is lost

- No test goes altogether. One case does: a repository with none of A's peculiarities is no longer a case of its own; B to F each use one.
- No everyday test runs a real command any more. A task that changes what a Confined command can see is to run `elk integrations`.

## From the review of 7d5f380

To be done with step 5:

- writing-tests.org, the table of the doubles: take out `(signal NUMBER)`; a command killed inside bubblewrap is `(exit 137)`; nothing may follow `hold` or `(exit CODE)`; `doubles-try-row` has the key `:text`.
- test/integrations/separate-emacs.el, `separate-emacs-elsewhere`: its error tells the exit status.
- `try-test--descendants` and `try-test--running-p`: they go, where the move of the command tests leaves nobody who uses them.
- That bubblewrap itself is ended by a signal is not shown on the double, and no test is added for it.
