---
carried-out: 9807809 6121487 8e1d1b7 741db50
reviewed: 8e1d1b7
---

Six tests that are slow by themselves go from 24 seconds to 1.3. None is taken out. Two of them are slow because the harness is, for the user too: that is mended first, in a commit of its own.

## What was looked at first

epic-12-story-3-task-10c.md, "Where the time is now"; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; each test and the code it guards. Measured with Emacs's profiler, on a copy of 8c875d1 on 2027-01-01.

## Where the seconds go

The tests of the views and of the provider in one process; "After step 1" is the two by themselves. The six took 38 to 48 seconds when other work went on beside them; the shares are the same.

| Test | Now | After step 1 | After all | What its seconds go to |
|---|---|---|---|---|
| `views-leave-each-place-on-its-own-text-as-a-question-comes-above-it` | 7.5 | 1.9 | 0.16 | 81 of 100: whether the Extension has the name of a library. The rest: 60 Conversations |
| `views-show-a-long-extension-whole-with-its-escapes-and-marks` | 5.1 | 1.4 | 0.18 | 78 of 100: the same. The rest: 166 presses for 504 lines |
| `raw-api-transcript-texts-come-back-as-written-and-forked` | 3.7 | | 0.14 | nearly all: five long texts, each written and read twice over, then in a fork |
| `raw-api-request-takes-a-response-in-pieces-for-whole-from-its-finish-reason` | 3.2 | | 0.25 | half: making a new reader, two for each byte of three responses |
| `raw-api-request-reads-pieces-split-at-any-byte` | 3.2 | | 0.11 | the response read anew for each length of a part, from one byte to the whole, in three forms |
| `raw-api-start-reads-a-text-as-it-was` | 1.4 | | 0.49 | 1.2: the same five long texts |
| **All** | **24.1** | | **1.3** | |

All 498 tests of these two groups took 67 seconds, and 38 after: step 1 quickens others too.

**What was tried.** Every step below, and each break in the tables, before and after. Not tried: `elk test` and `elk test-4x`, a graphical frame, the user's own `load-path`.

## What the user feels

While a Conversation asks whether to load an Extension, `emacs-as-harness--check-extension` runs at each press of C-c C-c and as the question comes up. It follows the links of every folder in `load-path`, to leave out the Extension's own, before it looks for a library of that name.

| Folders in `load-path` | One check now | After step 1 | A press now | After |
|---|---|---|---|---|
| 26, as in `emacs -Q` | 18 ms | 1.4 ms | | |
| 226, 200 made-up packages more | 179 ms | 14 ms | 222 ms, the middle one of 166 | 24 ms |

So with 200 packages each press lags by about a fifth of a second, and up to twice that on a busy machine. To read an Extension of 500 lines takes many presses. No performance record stands, so no record calls it a fault.

The four others show nothing slow for the user: a text of 0.7 MB is written in 0.12 seconds and read in 0.19.

## Steps

Three commits: step 1, step 2, steps 3 to 5.

1. emacs-as-harness-tools.el, `emacs-as-harness--check-extension`. What it refuses stays the same. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error, "is the name of a library Emacs has"; ADR-15, Decision.)
   - The two cheap looks come first: whether the user approved a version, and whether the file was loaded.
   - Then `locate-library` with the whole `load-path`. Only where that finds something are the folders compared, as now.
   - No new test: the rule has its tests, and no time is asserted. With the Extension's own folder no longer left out, `emacs-as-harness-try-takes-a-file-on-load-path-for-no-library` fails, before and after.

2. test/emacs-as-harness-views-test.el.
   - `views-leave-each-place-…`: two Conversations for 60. (**UI-152: The question before the running Emacs is changed**, "As it is asked, point stays where it is, and is not on the question", and "Point is not on the question: it goes to the first line of the question, and does nothing else".)
     - The names that stay: "Load eah-views-test-under in", which begins as the question does, and "Message", the field's label with twelve requests above it. "describe_key" and "Change this Emacs?" go: every break that failed them failed "Load …" too.
     - All the places are in one Conversation: point at column 3, the mark at column 0 with text selected, a second window at column 0, and a window that shows another Buffer meanwhile, at the line's end. The four are compared at once. *Do* split the third window to the side: the frame is too low for three above each other.
     - Then, from each of the three windows, C-l and C-c C-c load nothing.
   - `views-show-a-long-extension-…`: 41 lines for 501, and 44 for 504. That is four times the window. (**UI-149: The question before an Extension of one file is loaded**, its words; UI-152, "it shows the next part, scrolling to the start".)

3. test/raw-api-start-test.el. (**IO-138: Canonical transcript message encoding**, Each field: text.)
   - The long texts leave `start-test--texts`, so that the test through the writer and a fork has the eleven short ones. (**IO-27: Canonical transcript fork encoding**, Format.)
   - `raw-api-start-reads-a-text-as-it-was` has two long ones of its own: 300,000 commas, since Org's own function fails from some 266,700, and 20,000 `src_` in a row. The 300 made-up texts stay.
   - A line of 2 MB, 20,000 pieces of code, and 1 MB go: no break was found that they alone fail.

4. test/raw-api-request-test.el. (**IO-125: OpenAI-style raw API response in pieces**, Each field: event, and "The message is whole once a finish_reason or [DONE] has come".)
   - `…-split-at-any-byte`: parts of 1, 2, 3, 5, 7, 11, and 64 bytes, and the whole, for each of the three line ends. Parts of one byte split at every place; the others have more after the split.
   - `…-for-whole-from-its-finish-reason`: where the time limit passes, one reader for each response is given byte after byte and asked after each, which changes nothing in it; the first byte at which it says `whole` is compared. Where the response ends, three cuts: one byte before that place, at it, and the whole. The table of other responses stays.

5. How to write tests here, "Fewer tests, by less code", two lessons. *Do* look with the profiler at what a slow test spends its time on before cutting its cases: it may be the harness. *Do* put places that do not touch each other into one Conversation. Then `elk test` and `elk test-4x`, and the seconds before and after in the commits' messages. `elk acceptance` is not needed.

Make each break below before the test is changed, and after, and take it out again. (How to write tests here, "Seeing a test fail".)

## The breaks

Each failed the same test before and after, but where the table says otherwise.

| Break | Fails |
|---|---|
| `emacs-as-harness-views--put` puts the items at the end in anew too | `views-leave-each-place-…`, by "Load …" |
| `emacs-as-harness-views--following` keeps the number of a place on the label as a question comes | the same, by "Message" |
| C-c C-c with point off the question does what it does on it | the same |
| every letter gets a mark of direction; the lines are miscounted; the text is cut after 30 lines; C-c C-c never goes to the start; it does not scroll | `views-show-a-long-extension-…` |
| a text is written without Org's commas; the end of a block is looked for by an expression that overflows | both tests of texts |
| Org's function takes the commas away; the start of a name is looked for by an expression that overflows | both before; `raw-api-start-reads-a-text-as-it-was` after |
| a CR at the end of a part forgotten; the next byte always passed over; CRLF taken for two line ends; that a CR came never forgotten; the byte order mark left in; each part decoded by itself | `…-split-at-any-byte` |
| what is left of a part dropped; the parts joined in the wrong order; whole before the event has ended | both tests of pieces |
| `finish_reason` not taken for the end; the time limit, or the end, after it taken for cut off; a chunk waited for whole; what was not read yet dropped | `…-for-whole-from-its-finish-reason` |

- C-c C-c that loads without the end having been in sight fails `views-show-a-long-extension-…` neither before nor after. Whether another test holds it was not looked at.
- A search for `src_` that starts over at each place fails neither: the 20,000 then take more than a minute before, and 58 seconds after, and the test passes. No test asserts a time, so this shows only as a run that is slow.

## What is lost

- Each place at each of three columns, and with each of four names.
- A response cut at every byte where it ends: three cuts are left. Parts of every length.
- Texts of 1 and 2 MB. A reader that is slow only there would not be noticed; before, it would have shown only as a slow run.

## For the record keeper

Is step 1 taken in with this task? Recommended: yes. It changes nothing that a record says, it is what the user feels, and without it the two tests of the views are quick only because they ask less often.
