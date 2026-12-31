---
carried-out: 9bfc76f 0e1e5f2 4bb99b2
---

The tests of a Conversation's turns get their answers from a double, and start no server. Epic 11 writes its tests with it.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, and Test doubles in Emacs Lisp, "Four fakes, tried on the harness's code", whose code this begins from. e-unit has doubles for single functions, and none for a connection or the clock.

A trial on 2026-12-31 put that fake connection, answering by itself, under `start-test--call-after-turns`, for 19 tests that call it or `start-test--ask`:

- 18 passed as they stand; the 19 took 4.6 seconds in place of 13.8. The harness's own HTTP client ran in all of them.
- `raw-api-send-may-take-as-many-requests-again` failed: its further message did not end as waiting. Why was not looked into.
- `raw-api-start-goes-on-after-a-tool-that-reaches-the-time-limit` runs the real grep, and is not among the 19. With `make-process` stood in for, it failed, and an error in a sentinel could end the whole run with no test named. A second try to leave `make-process` real ended the run too. **To do:** find why.
- `make-pipe-process` in Emacs 31.1 warns that it does not know `:plist`. `set-process-plist` is there for it.

## Steps

1. The runner and the notes first, a commit of their own.
   - In the Elkfile, "../mock-fs.el" in place of "../e-unit.el/mock-fs.el", at both places. The copy there is at the same commit, b15c342. `grep -rn "e-unit.el/mock-fs"` then finds it in no file but the plans and the notes below.
   - `test-4x` says of each of its four processes how long it took. Where one ends more than 20 seconds after the others, tell the foreman: dealing the tests out by their time is then worth a task.
   - writing-tests.org, Reading the output of a run: the command loads ../mock-fs.el, and no longer sets `e-unit--scan-assertion-positions` aside, since e-unit looks up the line of each assertion alone since its commit d802ec7. Run the command as it then stands.
   - emacs-test-tools.org: the source of Mock-FS is its own repository, and "Two ways to run every test" gets today's times.
   - test-doubles.org: e-unit's `with-mock` was mended in its commit f28d56c. It checks only where its body came to its end, and an expectation not met is a failed assertion. Mend the row on `(with-mock f :times 1 (error "what went wrong"))`, running it first; take out the advice to use `with-spy` in its place for that reason, and the first proposal under "What would be better changed in e-unit".
   - test-doubles.org, "What follows for our tests", 5 and 6, and "What no double shows": the record keeper decided otherwise on 2026-12-31. Git is stood in for by recorded answers, and four acceptance tests hold what epic-12.md, "What is given up", names.

2. test/doubles.el, which provides `doubles`. It holds these, and no more. (Test doubles in Emacs Lisp, "What follows for our tests", 2 and 3.)
   - The clock: `doubles-with-clock`, and `doubles-advance`, which runs each timer that comes due, in order, and waits for nothing.
   - The connection: a stand-in for `make-network-process` and for the functions that ask a process about itself, which lead every other process to the real function. `make-process` is not touched. Each fake process is deleted as the block ends.
   - The provider, on both: `doubles-with-provider` takes the responses in turn, each the text of a body, and gives the last again once they are used up, as the server does. A GET of the list of models gets the server's list. `doubles-requests` gives the body of each request in order, and `doubles-lists` the requests for the list.
   - A connection to another address than the one the block names is an error that says so.

3. `doubles-run-until`, which advances the clock by small steps until a function gives non-nil, for 60 seconds of that clock at most, and then fails with what it waited for. It takes the place of the loops around `accept-process-output` in these tests.

4. Tests of the doubles themselves, in test/doubles-test.el, few: a response comes to the harness's client whole; one cut off before its end; nothing for longer than the limit; a second request gets the second response. Each asserts the outcome that Test doubles in Emacs Lisp, "An answer over HTTP, in pieces", gives for the same case. The run on a real socket comes with the acceptance test.

5. `start-test--call-after-turns` on `doubles-with-provider`: no Python, no port, no file of requests. It gives its function what it gives today. (**UC-110: Get the model's answer in a Conversation**, Main success scenario steps 1 to 4; **IO-146: OpenAI-style raw API interaction messages**, Format; **IO-118: OpenAI-style raw API list of models**, the paragraph on when it is sent.)
   - What it asserts of the list of models stays: asked for once, after the first request, by a connection of its own.
   - `start-test--contents-sent` takes the bodies from `doubles-requests`.
   - Tests that set `start-test--server` to more than "turns", or need a real endpoint, keep the server under another name of the helper until task 3. Name them in the commit's message.
   - Look into the two tests the trial left open. Where the cause is the double, mend the double and not the test.

6. No assertion and no citation of the 47 tests changes. For three of them, `raw-api-start-goes-on-until-the-model-answers`, `raw-api-start-stops-a-model-at-the-request-limit`, and `raw-api-start-sends-nothing-where-there-is-no-key`, break the code they guard and see each fail. (How to write tests here, Seeing a test fail.)

7. How to write tests here gets a heading on the doubles: the names, one test as an example, and that a test of a Conversation begins there. Test doubles in Emacs Lisp gets what the trial above showed.

8. Run `elk test` and `elk test-4x`. Write into the commit's message the time of the 47 tests before and after, run by themselves. They took 70 seconds as measured, 62 of them waiting. About 65 less are expected over the four processes, and so 16 of the run. Where they save less than 40, stop and tell the foreman.

## Known, and left

- The other tests with the Python server, tasks 3 and 4, and the file raw_api_server.py, which the third acceptance test keeps.
- Files are real, in a folder under the temporary directory: the transcript is written by `emacs-as-harness--replace-file`, past mock-fs.
