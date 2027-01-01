---
carried-out: d8650a8 f2fa5d8 c906455 f10cae3
---

`elk acceptance` runs test/acceptance.el, in an Emacs with a throwaway HOME, and the tests that quit, kill, or unload a real Emacs move there. The Conversation from its first message to its merge comes into the same file with epic-12-story-1-task-6a.md.

## What was looked at first

Task 6 of epic-12.md is two plans, since the runner is worth a review by itself before a real model and a real Project hang on it. This is the first.

**ADR-15: Use what Emacs and its packages have before writing our own**, Decision. e-unit runs one file by its name, `e-unit-run-file`, and returns the results; nothing of it needs to change. `elk test` and `elk test-4x` take files that end in `-test.el` alone, so neither picks up acceptance.el. e-unit does nothing with `:tags`.

A trial on a copy of 2342204 had the task of step 1, with the test of 6a in the file:

| Tried | Came out |
|---|---|
| a whole run | 17 seconds; no folder left |
| the endpoint not set | says so and fails, nothing started |
| interrupted after 2 seconds, and ended with TERM after 6.5 | over in 0.1 second; no folder left; after TERM one program of the test still ran, in the folder that was gone |
| the eight tests below, where they are today, with that same environment | all pass, 15 seconds, 9.4 of them `emacs-as-harness-keeps-in-the-directory-emacs-uses` |

## Steps

Two commits: steps 1 and 2, then 3 to 5.

1. The Elkfile: the task `acceptance`. (epic-12.md, "The acceptance tests"; AGENTS.md, "How we test".)
   - First it looks for what the tests need: EMACS_AS_HARNESS_TEST_ENDPOINT, EMACS_AS_HARNESS_TEST_MODEL, git, bwrap, python3, and ETAF, which the two tests of the list load (**ADR-27: Show the list of Conversations and other panels with ETAF, apart from the core**, Consequences). It names all that is missing at once, starts nothing, and fails. Nothing is skipped. The endpoint and the model are read from these two variables alone. No file gives either, and no default stands in for them.
   - It makes one folder, by its true name, and starts one Emacs in it, as `emacs-as-harness-elk--test-process` does: `-Q --batch`, SIGPIPE ignored, the same load path. That Emacs runs `e-unit-run-file` on test/acceptance.el, prints `ran N`, and exits with 1 where a test failed. Share what the two have in common in one function.
   - The environment of that Emacs is made anew and not taken over: HOME and TMPDIR, two folders in the one made; GIT_CONFIG_NOSYSTEM=1; TERM; and of the user's only PATH, the locale, GUIX_LOCPATH, and the two variables above. So no Git setting, key, agent, proxy, or display of the user's is there to be reached. (**BR-17: User source state changes only by a change the user approved**, Rule; How to write tests here, "A process started under another HOME" and "A change to what the harness does of its own accord", on inherited variables.)
   - What it prints is shown as it comes, so that the last step is seen where the run is ended.
   - It ends the run after 10 minutes, and says so.
   - The clean-up runs however the task ends: from `unwind-protect`, and from `kill-emacs-hook`, since a signal runs the hook alone. It sends the Emacs TERM and waits for it, 10 seconds at most; then ends, by its process id, each program whose working directory lies in the folder (/proc/PID/cwd), and waits for those; then deletes the folder, having given back write permission where a test took it. *Do not* ask `process-live-p` in the hook: Emacs takes no note of an ended process there, and the trial waited its time out. Ask `process-attributes` whether it is gone or a zombie.
   - It fails where the exit status is not 0, or where `ran N` does not come. `emacs-as-harness-elk--cut-short` says already how such a process ended.

2. test/acceptance.el. It requires e-unit, test-home, doubles, and the harness, in the order How to write tests here gives, "The doubles of the provider and the clock". Every name of its own begins with `acceptance-`. At its head, in two lines: that these tests use the real systems on purpose, and that a new one needs the record keeper's agreement (AGENTS.md, "How we test").

3. Move these eight, with their citations, and add `:tags (acceptance)`. Steps and assertions stay as they are. Take each from the commit this task begins at: work under way changes citations in these files.

   | Test | From | What it needs |
   |---|---|---|
   | `list-unloaded-follows-nothing`, `list-unloaded-leaves-no-list-behind` | emacs-as-harness-list-test.el | stand there within the look for ETAF; here the task has looked |
   | `views-unloaded-follows-nothing` | emacs-as-harness-views-test.el | |
   | `emacs-as-harness-unload-takes-advice-away` | emacs-as-harness-test.el | |
   | `emacs-as-harness-keeps-in-the-directory-emacs-uses` | emacs-as-harness-test.el | `emacs-as-harness-test--bytes`, which 15 other places there use: a copy. Read: its script does quit its Emacs, so it moves |
   | `raw-api-request-ends-where-harness-is-unloaded`, `raw-api-request-drops-a-tools-operation-where-harness-is-unloaded` | raw-api-request-test.el | |
   | `raw-api-start-keeps-what-came-as-emacs-is-quit` | raw-api-start-test.el | `start-test--quit-script`, which it alone uses, moves with it. `start-test--call-with-sessions`, `--messages`, and `--after-the-first` are copied, and the response it makes with `--stream` and `--piece` is written out |

   - The copies take names with `acceptance-`. *Do not* load another test file for a helper: its tests would be registered and run too.
   - `emacs-as-harness-merge-is-whole-where-emacs-is-killed` stays where it is until task 9, and test/provider-end-to-end-test.el stays as it is (below).
   - `elk test-4x` then runs eight tests fewer, and says so in its count. No other test goes.

4. See each fail where it now stands, with these breaks, each taken out again. (How to write tests here, "Seeing a test fail".)

   | Break | Fails |
   |---|---|
   | `emacs-as-harness-list-unload-function` takes off no hook | `list-unloaded-follows-nothing` |
   | it does not kill the list's Buffer | `list-unloaded-leaves-no-list-behind` |
   | `emacs-as-harness-views-unload-function` takes off no hook | `views-unloaded-follows-nothing` |
   | `emacs-as-harness-unload-function` leaves the advice | `emacs-as-harness-unload-takes-advice-away` |
   | it ends no request | the two of raw-api-request-test.el |
   | `emacs-as-harness--quit` does nothing | `raw-api-start-keeps-what-came-as-emacs-is-quit` |
   | `emacs-as-harness--kept-directory` is always below ~/.emacs.d | `emacs-as-harness-keeps-in-the-directory-emacs-uses` |

   These were not tried for this plan. Where one fails nothing, tell the foreman; *do not* change the test.

   Then the runner: with each thing step 1 looks for taken away in turn; with a test that waits for ever, the limit set to 5 seconds for it; and interrupted, and sent TERM, in the middle. Each time no folder is left, and no program whose working directory was in it.

5. Local Emacs test tool notes, a heading on `elk acceptance`: how to run it, with a made-up address as "A real server for the end-to-end tests" has it; what it needs; how long it took; and who runs it, by a link to epic-12.md, "The acceptance tests". There too: an ended process in `kill-emacs-hook`, with the code that shows it and its output.

6. Run `elk acceptance`, `elk test`, and `elk test-4x`. Put into the message of the second commit how long each took.

## What becomes of test/provider-end-to-end-test.el

Nothing in this task. epic-12.md, "What is given up", has its seven tests held from now on by step 1 of the first acceptance test, and lets go of two requests at once, the choice from the list, the chart, and the Buffer. No task of the epic names their removal. Until then `elk test` and `elk test-4x` go on leaving them out where EMACS_AS_HARNESS_TEST_ENDPOINT is not set: *do* give the variable to the one command, and *do not* export it, or everyday tests ask the real model.

## Known, and left

- `emacs-as-harness-keeps-in-the-directory-emacs-uses` takes 9.4 seconds, perhaps for its terminal's type, xterm, as task 5 found of another. It moves as it is.
- AGENTS.md says "planned, not there yet" of `elk acceptance`. The foreman has the record keeper's word on those words.
