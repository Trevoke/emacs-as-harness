---
carried-out: 7fb1d6c 121efa4 e06ca03 7d5f380
reviewed: 7d5f380
---

The tests that try an Extension go from 43 seconds to about 6. test/doubles.el gets a double for the programs the harness confines; the second acceptance test, agreed to on 2026-12-31, holds what only the real ones show. This is the first part, whole. Commands come after it, and are named at the end.

## What was looked at first

epic-12.md, "The acceptance tests" and "What is given up"; epic-12-story-3-task-10.md to -10c.md; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el; Confined commands and a separate Emacs, "How long a try takes". Measured on a copy of 5384f63 on 2027-01-01, each file by itself in one process.

**The sandbox is not what takes the time.** To start bubblewrap and end it takes 6 ms.

| | Tests | Seconds | Starts of bubblewrap | What the seconds go to |
|---|---|---|---|---|
| emacs-as-harness-try-test.el | 58 | 43 | about 50 | the separate Emacs, 0.65 a try, of which 0.57 is loading the harness |
| emacs-as-harness-command-test.el, filters | 14 | 34 | about 105 | Git, and two waits of 5 seconds |
| the same, `run_command` and the rest | 19 | 8.5 | about 40 | Git; 2 in one `sleep 2`; 1 in a time limit of 1 second |

Beside other work the two files took 90 and 87. So a double for bubblewrap makes the first group quick, and takes little from the second unless Git goes too.

**What was tried.** The double, in a file of its own; the 13 tests of step 3; step 4 in a shorter form; the one text of step 5; six states of step 6; and 16 breaks, before and after. Two blocks of `run_command` on the double for Git, for the part after this. Not tried: step 2; the confinement in step 5; `elk test`, `elk test-4x`, and `elk acceptance`.

## The tests and their seconds

| Tests, `emacs-as-harness-try-…` | Now | Then |
|---|---|---|
| 13 that need a try only to get to a question or a load | 12.8 | 3.4 on the double; what is left is Git and the views |
| 7 of what our code makes of a try's end | 11.9 | 0.5 on the double |
| 12 of what an Extension redefines | 9.7 | two small ones on the double, 0.1; the rest in `elk acceptance`, one try, 1.2 |
| 6 of what the separate Emacs can reach and read | 7.3 | `elk acceptance`, about 2 (not tried); one on the double |
| `has-commands-of-the-extensions-see-the-harness` | 0.7 | as it is, until the commands' part |
| 19 that start no try | 1.5 | as they are |

`elk acceptance` takes about 10 seconds more.

## The double

`(doubles-with-programs ROWS BODY)`, on the double clock. It stands in for `make-process`, so that `emacs-as-harness--start-confined` itself runs, and only for the three names the harness confines under: -try, -command, and -filters. Any other program is started as before.

- A row is `(RUN . STEPS)`. RUN is the whole text of a command, or `(try NAME)`. Nothing is matched by its beginning.
- STEPS are as in `doubles-with-provider`: a text is one read, a number is seconds that pass, `hold` goes on until it is stopped. `(exit 3)` or `(signal 9)` ends it; with neither it ends with 0. A function of the call, with its `:input`, `:text`, and `:options`, may give them.
- They begin once the input is closed.
- `(doubles-try-row NAME :error :changed :defined :provided)` is the row of a try, with the word the harness sent it.

So `("make" "begun\n" hold)` is a command that is stopped, and `("make" 40 "done\n" (exit 2))` a slow one that fails.

It faults, and so fails the block, also where the package catches the error:

- where the program is not started through `emacs-as-harness--try-shell` and bwrap, or with an environment;
- where the first options are not, in order, those **IO-96: What the separate Emacs that tries an Extension can see**, Format, gives: `--unshare-all` to `--dev /dev`. They are written out in the double, not taken from the package;
- for an option it does not know, or a bound path that is not there, where bubblewrap would refuse;
- where a bound path is or holds HOME or the Session storage root;
- for a try with any `--bind`, without its text, or not in /tmp;
- for a program no row answers, and for one that still runs as the block ends.

It does not compare the other binds: they differ by machine. A test that is about one reads `:options`. It confines nothing, and shows nothing of what a program could reach.

## Steps

Two commits: steps 1 to 4, and 5 to 7. In the first, no old test goes before its breaks are made. No file of the package changes.

1. test/doubles.el: the above, some 170 lines in the trial.
   - The process is a pipe of Emacs's own, as a connection's is, under a property of its own, `doubles-program`, so that the two doubles can be nested. `doubles--program-p` passes over it: else the clock stands still.
   - Stood in for in the block: `make-process`, `process-status`, `process-exit-status`, `process-send-string`, `process-send-eof`, `kill-process`, `delete-process`, and `executable-find` for "bwrap" alone. bwrap need not be installed.
   - *Do* keep HOME as bwrap is looked for. At `make-process` the environment is empty, and "~" is another folder: in the trial the check of HOME passed for that.
   - `delete-process` calls the sentinel at once, with "killed\n"; `kill-process` does so from a timer.

2. test/doubles-test.el, four tests, each seen to fail first: the steps in order, with a wait and an end; stopped by `delete-process` and by `kill-process`; each fault, in one table; a program of another name is started for real.

3. Thirteen tests keep their names, citations, and assertions, and get one row each, for the Extension they name. All passed so in the trial.
   - `eah-own` has `:defined ("eah-own-old")`, `insert-date` its command, and `eah-bad` `:error "no luck"`.
   - They are: `loads-the-users-own-edit-once-they-agree`, `lets-the-text-be-scrolled-while-it-asks`, `takes-no-key-typed-before-its-question`, `asks-again-where-the-version-before-changed`, `takes-a-file-on-load-path-for-no-library`, `leaves-the-reply-where-a-quit-ends-the-load`, `draws-the-commands-question-as-its-text-is`, `writes-over-no-edit-that-could-not-be-committed`, `loads-the-users-edit-where-git-has-no-name`, `asks-nothing-of-a-file-that-cannot-be-loaded`, `then-ask-and-load-insert-date`, `has-an-extension-built-in-a-worktree`, and `loads-what-was-shown-where-the-file-changes`.
   - Git stays real in them until task 13.

4. What our code makes of a try's end. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error; **UI-134: The reply once an Extension is loaded, or not**, cases 5 and 6; **IO-96**, the paragraph on the writer.)
   - `gives-the-error-of-a-text-that-does-not-load`, one table: loaded; an error beyond ASCII; one of 5000 characters, cut to 2000; not provided; ended before it said anything; a forged last line without the word; "bwrap: …" with status 1; the same words after "loading"; status 1 and no words; a backtrace with Emacs's words in it, short and long. `gives-no-more-of-an-error-than-2000-characters` and the first two parts of `says-why-the-separate-emacs-failed-before-the-text` are rows of it. The third part, no temporary folder, stays a test.
   - `ends-in-time-and-leaves-nothing`: `hold`, nothing given before 30 seconds and the error at 30; too much output, the error *with no such time passed*, since both have the same words; a try that is dropped gives nothing; and no temporary folder is left. `takes-no-more-than-its-limit-of-output` goes into it.
   - `is-ended-by-a-quit-in-the-command`: the row sets a timer of 0 seconds that quits, and holds. *Do not* quit in the row itself: that is before the wait, and the break of `emacs-as-harness--await` then passes.
   - `loads-elsewhere-and-holds-nobody-up`: the call returns first, and nothing of the text is in this Emacs.
   - `shows-the-kept-file-of-each-loaded-extension`, by `:options`: the one file is bound, and not its folder; not for the Extension tried; not where it is gone. (**IO-96**, Each field: libraries.)
   - New, one assertion: with HOME on `load-path` the try goes through, so HOME was not shown.
   - Two of what is redefined, given `:changed` and `:defined`: `names-only-names-this-emacs-knows`, and `names-a-function-only-the-running-emacs-has` with the kept file. (**BR-66: The user is told what an Extension redefines**, Rule.)

5. test/acceptance.el, `acceptance-an-extension-is-tried-apart-and-then-loaded`. It is task 7 of epic-12.md, and takes its place. (**UC-112: Have a model write an Extension of one file**, Main success scenario; **UL-17: Confined command**; BR-66.)
   - *One text that redefines*, for the twelve tests: a function of its own; one and another that only the running Emacs has, by `defun` and `fset`; three of the harness's; `find-file` advised, and a made-up name; a method of `seq-length`; `org-mode` after `(require 'org)`; `dired-mode` in a form that waits; a file it writes and loads; advice before its library comes, and advice whose library never does; `seq-contains-p` only called, `seq-position` called and then set, and `backward-word` set to what was computed for another; a primitive set, and one advised. The names are compared as one list, so what is not to be named is held too.
   - *Do* take `upcase-word` for the primitive, not `car-safe`: with that one set, the separate Emacs itself lost the method of `seq-length`.
   - *One text that reaches out*, for five tests: a file of the home and a transcript, both where a folder would show them; the secret in both environments; a port open outside; a folder this Emacs holds open, by 7 and by 12, in an Emacs whose harness is links; a write outside, looked for from outside; and `é` under a cookie that names utf-16. Each is seen to work outside first. (How to write tests here, "What a test of a confined program can be fooled by".)
   - A text that starts `sleep` and loops is dropped, and no process is left.
   - Then insert-date is tried for real, asked about, and loaded.

6. test/acceptance.el, `doubles-programs-answer-as-the-separate-emacs-does`. It is the list of programs epic-12.md names under "The acceptance tests".
   - Ten states, each a real try and one on the double: loads; signals `é — 日本語`; quits; does not provide; ends before its last line; reads the input; cannot be read to its end; prints a forged last line; prints "bwrap: …"; and loops, with a limit of 2 seconds.
   - Compared are all it printed, the word named, each status and event the sentinel was given, and the outcome. 0.65 seconds a state.
   - Each text has a lexical-binding line, or Emacs adds a warning. In the trial one answer written by hand was wrong: a function the text defines is named twice. *Do* mend the row, not the comparison.
   - See it fail with one row changed.

7. Compare the 25 old tests with steps 4 to 6, one by one; tell the foreman any assertion that has no place. Then they go. How to write tests here: the names of the double, and the lessons marked *do* above. Test doubles in Emacs Lisp, "What follows for our tests": that the sandbox takes 6 ms, and the separate Emacs the rest. In the Elkfile the try tests are no longer skipped without bwrap; the one that still starts it skips itself. `elk test`, `elk test-4x`, `elk acceptance`; the seconds before and after in the message.

## The breaks

Made before the old tests go, and again after. In emacs-as-harness-tools.el, but the last three, in emacs-as-harness-try.el. The results are the trial's.

| Break | Before | After |
|---|---|---|
| no time limit | `ends-in-time`, `is-ended-by-a-quit` | `ends-in-time` |
| no limit of output | `takes-no-more` | `ends-in-time` |
| a dropped try not ended | `ends-in-time`, `is-ended-by-a-quit` | the same |
| the temporary folder not deleted | `ends-in-time` | the same |
| the wait not ended by a quit | `is-ended-by-a-quit` | the same |
| loaded, though not provided | `gives-the-error` | the same |
| asked about, though it did not load | `asks-nothing` | the same |
| what it redefines not told | `loads-the-users-own-edit` | the same |
| `--unshare-all` weakened | `reaches-no-network` | every test on the double |
| an environment passed on | `keeps-the-text-from-what-is-outside` | every test on the double |
| `--clearenv` taken out | none | every test on the double |
| HOME shown | `keeps-the-text-from-what-is-outside` | the new one of step 4 |
| changed functions not kept | eight of the twelve | step 5 |
| a file the text writes taken for a library | `names-what-a-file-the-text-writes-redefines` | step 5 |
| what Emacs computes for a generic function not kept | `names-no-generic-function` | step 5 |

To be found: a break for the word at the head of the last line. The one tried failed nothing, before or after. And one for each row of step 4's table that none above fails.

## What is lost

- No everyday test runs emacs-as-harness-try.el any more. A fault there shows at the next `elk acceptance`, so a task that changes it is to run that.
- A new Emacs that words an error otherwise shows there too, and not before.

## For the record keeper

1. Do the tests of what an Extension redefines and can reach leave the everyday tests for the one acceptance test agreed to on 2026-12-31, all their cases kept? Recommended: yes. Kept in the everyday tests, the two texts would cost about 2 seconds of a real separate Emacs.
2. Is `doubles-programs-answer-as-the-separate-emacs-does` added to `elk acceptance`, some 7 seconds? Recommended: yes. It found a wrong answer on its first run.
3. For the part after this: do the 14 tests of filters go the same way, one or two broad ones in `elk acceptance`, and the double for what our code does with the answer? Recommended: yes. They are 34 seconds, and most of their claims were let go on 2026-12-31. The plan will list each that would go.

## The rest, each a plan of its own

- **11a, `run_command`**, some 15 tests, 8 seconds to about 1. On both doubles two blocks passed in 0.6 seconds: seven ends of a command, a slow one past the provider's limit, a time limit, both ends of much output, and that the Worktree alone is bound to be written. Git needs two rows more, `count-objects` and `rev-parse --git-common-dir`. Stopped by the user is not done: the trial's try at it failed, its Conversation not being under way. Step 3 of the first acceptance test holds the real confinement already.
- **11b, filters**, 14 tests, 34 seconds: after question 3. `a-quit-ends-a-check-as-a-filter-runs-outside` is 10.5 of them: twice, before the moment it is about, a `git add` of the harness waits out the filter's `sleep 5`. A shorter sleep, with the limit of 3 seconds it asserts made shorter too, may save most of that in two lines.
