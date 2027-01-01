---
carried-out: fcab6bd 7014628 5120d9d 6231388
---

The time limit of a Tool, the questions that count no time, and what follows a Tool or an answer in a Conversation and in its view pass on the clock of test/doubles.el. No test of these waits in real time any more.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, Decision, and test/doubles.el as task 4 left it. Every test was measured on 2026-12-31 with task 4 carried out: 1012 tests, 404 to 413 seconds over four processes.

A trial on a copy made the changes of steps 1 to 5. Each group below was run by itself, in one process, before and after:

| Group | File | Tests run | Before | After |
|---|---|---|---|---|
| a Tool's end and its time limit | emacs-as-harness-test.el | 63 | 23.7 s | 2.8 s |
| what follows a Tool, a stop, a resume | raw-api-start-test.el | 167 | 12.6 s | 7.2 s |
| the view | emacs-as-harness-views-test.el | 220 | 37.3 s | 32.3 s |

- Three tests of the first group take 15.6 seconds, and 0.01 after.
- In the views most of what was measured as waiting is work: `accept-process-output` runs the timers, and these bring the view up to date. `views-leave-each-place-on-its-own-text-as-a-question-comes-above-it` seems to wait 10 seconds and gains 2.7. The rest of it is for task 15.
- All tests passed that pass today. The breaks named below, each run before and after, failed the same tests, one more in one case.

## Steps

Three commits: steps 1 to 3, step 4, step 5; step 6 goes with the last. Before a group moves, run it with its breaks and keep the names that fail. After, the same names fail, or more. Take each break out again. (How to write tests here, "Seeing a test fail".)

1. test/doubles.el: `doubles-with-clock` stands in for `with-timeout-suspend` too, and gives each timer's time left by the block's clock. The harness stops a Tool's limit with it while a question is open. The real one measures by the real now, so the limit comes back later by as much as the clock was ahead at the question, and in the trial a function went on past it. A test in test/doubles-test.el, seen to fail first: of a limit of 1 second, 0.7 pass, it is suspended, 5 pass, it goes on, and it ends 0.3 later, not before. (Test doubles in Emacs Lisp, "The clock"; Emacs Lisp HTTP and JSON interfaces, "What ends a function that takes too long".) This is the only addition.

2. The tests of `emacs-as-harness--call-tool`, `--carry-out`, and `--later` in emacs-as-harness-test.el. (**BR-44: A Tool's operation ends once, and in time**, Rule and Examples 1, 2, and 4; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule and Example 5; **DD-27: Provider time limit defcustom**, ProviderSeconds doc comment.)
   - `emacs-as-harness-test--carry-out`, `--asking`, `--end-within-a-second`, and `--request` run on the clock, and so does the whole body of each test that compares timers or waits itself. A timer set before the block is not seen in it: the list a test compares with is taken inside.
   - `emacs-as-harness-test--wait` goes to `doubles-run-until` on the clock, with its 30 seconds. Off it, it stays as it is, for the tests of grep that call it themselves. Those that go through `--request` pass on the clock, which goes as time does while grep is there.
   - A function that waits, `(sleep-for 3)`, becomes one that lets the time pass, `doubles-advance`: the limit ends it from there. A function that keeps Emacs busy runs no timer: it moves `doubles-clock-ahead` alone. *Do not* use `doubles-advance` for it: the limit would end it, and the test of a result given late would try another thing.
   - All cases, and all assertions, stay.
   - Breaks:

   | Break | These fail, before and after |
   |---|---|
   | the timer of the limit never due | `emacs-as-harness-call-tool-ends-a-tool-at-the-time-limit` |
   | the limit inside the function never due | the same, and `…-counts-no-time-for-its-tools-question` |
   | the time of a question counted | `…-counts-no-time-for-its-tools-question`, `…-for-a-question-inside-another` |
   | a late result let stand | `…-ends-a-tool-at-the-time-limit`, `…-counts-no-time-for-its-tools-question` |
   | the limit not started again after a question | `…-counts-no-time-for-its-tools-question` |
   | a second end taken | `…-ends-a-tool-at-the-time-limit`, `…-passes-the-end-once-the-function-is-left`, `emacs-as-harness-carry-out-takes-the-first-end` |
   | the match data not saved | `emacs-as-harness-later-leaves-the-match-data-as-it-was` |
   | a result taken for none | 40 of the 63, nearly all that go through `--request` |

3. `emacs-as-harness-apropos-ends-a-slow-search-at-the-time-limit`: 1 second. It searches for a name that is not there, and inside the block a stand-in for `string-match-p` moves `doubles-clock-ahead` by 0.01 second a call and calls the real one. The search then ends at the limit by the harness's own look at the time, no timer having run. That it ended within 5 seconds is read from `doubles-clock-ahead`. (**BR-44**, Rule and Example 2; Describing the running Emacs from Emacs Lisp, "Matching many names takes longer than a timer can end".) Break: the deadline not looked at in `emacs-as-harness--matcher`; it fails before, after 32 seconds, and after.

4. `start-test--call-with-conversation` and `start-test--call-with-sessions` in raw-api-start-test.el run on the clock. `start-test--wait` and `start-test--wait-until` lose their half for real time: nothing calls them off the clock any more. (**UC-110: Get the model's answer in a Conversation**, Extensions 1b, 1d, 3b, and 4a; **BR-54: Every Tool call has an answer before the model is sent more**, Rule and Examples 1, 2, and 4; **BR-50: A Conversation goes on only once its transcript is whole**, Rule.)
   - Many of these tests hold that nothing more happens. `start-test--wait` lets 0.1 second pass and runs what is due, as before.
   - `raw-api-quit-writes-once-an-answer-whose-snapshot-is-being-made` keeps its Git until task 13.
   - Breaks:

   | Break | These fail, before and after |
   |---|---|
   | what drops a Tool's operation does nothing but forget it | `raw-api-start-drops-a-tools-operation-once-stopped` |
   | `emacs-as-harness--add` always says to go on | `raw-api-start-carries-out-nothing-once-stopped`, `…-ends-at-the-request-limit-as-before-it`, `…-goes-no-further-than-the-transcript`, `raw-api-send-writes-no-request-twice`, and seven more |
   | an interrupted call given no error | `raw-api-send-gives-each-interrupted-call-its-error`, `…-answers-a-call-whose-id-was-used-before`, `…-gives-way-to-a-message-sent-at-an-error`, `…-writes-no-request-twice`, `…-writes-the-errors-once-the-transcript-can-be-written` |
   | what was given to an earlier run taken | `raw-api-start-leaves-a-tools-question-open-once-stopped`, and eight more |
   | the limit's timer not cancelled as a Tool ends | `raw-api-start-is-asking-while-a-tools-question-is-open`, `…-goes-on-where-the-user-cancels-a-tools-question` |
   | an answer whose Snapshot is being made not kept as Emacs is quit | `raw-api-quit-writes-once-an-answer-whose-snapshot-is-being-made` |
   | the mark of a message cut off not read back | `raw-api-resume-and-send-after-a-message-cut-off`, and two more |
   | a stop that does not drop what is under way | `raw-api-start-stops-the-request-that-follows-a-tool`, and eight more |

5. `views-test--call` in emacs-as-harness-views-test.el runs on the clock, and with it `views-test--call-asking` and `views-test--call-loading`. (**UI-152: The question before the running Emacs is changed**, "As it is asked, point stays where it is, and is not on the question"; **UI-149: The question before an Extension of one file is loaded**; **UI-173: The view of one Conversation**, cases 3, 5, and 7.)
   - The 18 loops on `accept-process-output` become `doubles-run-until`, or `views-test--wait-for`, which goes to it; their 5 seconds stay. Each names what it waits for. A loop that ran out went on in silence; now the test fails there.
   - The two waits of ten times 10 ms become `doubles-advance` of 0.1.
   - A test with a provider of its own around `views-test--call` keeps its clock: a block inside another is the same clock.
   - try-test.el calls `views-test--call-loading` with a real try. The clock goes as time does there, and it passed.
   - Breaks:

   | Break | These fail, before and after |
   |---|---|
   | a question shown anew not begun again, in `emacs-as-harness-views--update` | `views-ask-a-question-shown-anew-from-the-beginning`, `views-ask-again-where-the-value-changed-meanwhile`, `views-have-the-start-of-each-question-seen-for-itself`, `views-have-the-end-of-each-question-seen-for-itself`, and three more |
   | the items at the end put in anew too, in `emacs-as-harness-views--put` | `views-leave-each-place-on-its-own-text-as-a-question-comes-above-it` |
   | point not at the end of the field once answered | `views-answer-the-question-first-and-refuse-from-the-field` |
   | a window on a question that is gone left where it is | `views-leave-the-next-question-to-be-answered-by-itself` |
   | the next Tool call not carried out | ten, among them `views-draw-the-next-question-of-a-view-as-its-text-is` and `views-show-that-an-extension-is-tried`; after, `views-leave-point-on-its-line-as-one-question-follows-another` too |

6. How to write tests here, the heading on the doubles: a function that waits and one that keeps Emacs busy, each on the clock, with one example, run. Test doubles in Emacs Lisp, "The doubles, tried on the suite": `with-timeout-suspend`, and that time measured in `accept-process-output` holds the work of the timers it runs.

7. Run `elk test` and `elk test-4x`. Write into the commits' messages the time of each group before and after, run by itself in one process. About 31 seconds less are expected for the three, and so 8 of the run. Where they save less than 24, stop and tell the foreman. Compare by group: the whole run differs by some 10 seconds from one time to the next.

## Known, and left

- With Git or a started program, for later tasks: `emacs-as-harness-an-answer-is-added-once-where-the-time-of-a-snapshot-then-passes`, 4 seconds, and the rest of emacs-as-harness-worktree-test.el, task 13; the three tests of read_code with fixed waits of 0.3 second and `raw-api-start-goes-on-after-a-tool-that-reaches-the-time-limit`, task 14; those of commands and of trying an Extension, tasks 11 and 12.
- `views-follow-in-a-window-on-another-frame`, 4.2 seconds, starts `sleep` for its terminal. The time goes to the terminal's type, xterm. With vt100, as `views-move-the-sign-of-a-view-on-another-frame` has it, it passed in under 0.1 second.
- Tests that quit or unload an Emacs of their own wait for the record keeper's word on where they belong.
- `views-use-of-the-core-what-an-extension-can` fails before and after: the views use three names private to the core. It comes from the work on Buffers, and is not mended here.
