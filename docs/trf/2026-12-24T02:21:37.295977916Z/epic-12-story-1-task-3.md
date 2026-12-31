---
carried-out: 1187c88 0e2559f
---

No test of raw-api-start-test.el starts the Python server any more: the nine that task 2 left there, and the 29 others.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, and test/doubles.el as it was being mended on 2026-12-31: it reads a request's Content-Length, `doubles-answer` leaves the connection open, and `doubles-run-until` takes its seconds.

A trial on 2026-12-31 put the additions of step 1 on a copy of the double, and stood in for the file's helpers alone. The tests' own bodies stayed as they are. Each test ran on the server and on the double, on the same machine.

- 32 of the 38 passed as they stand. Four gave what the server gives, but for a count that was never one: see step 2. Two start the server in their own body, `raw-api-start-returns-before-the-answer` and `raw-api-start-keeps-what-came-as-emacs-is-quit`. What the second needs was tried by itself, and gave the same on the double.
- The 38 took 114 seconds in the table, 107 with the nine as task 2 measured them. On the double they take under 4, once `raw-api-start-shows-a-message-as-it-is-written` waits on the clock.
- Five breaks of the harness, each run on the server and on the double, failed the same tests of those 32, with one exception named in step 4. With a wrong Content-Length five fail on the server, and nearly all on the double.

## Steps

Two commits: steps 1 to 5, then 6 to 8. Before a group moves, run it with its break on the server and keep the names that fail. After, run it with the same break: the same names fail, or more. Take the break out again.

1. test/doubles.el gets these, and no more, each with a test in test/doubles-test.el that gives what the server gave in the trial. (Test doubles in Emacs Lisp, "An answer over HTTP, in pieces".)
   - A response can be a list as well as the text of a body. In it, a text is given as it is, as one read; a number is that many seconds that pass; and at its end the connection closes, unless its last is `hold`. An empty list closes without a word. This gives part of a response, a stall at any point, comments that keep it alive, and a cut.
   - What is left of a response is kept with its connection, and not in the timer. It is dropped as the connection closes. In the trial a timer that held it was found by three tests: as a timer left behind, and twice as a place where the key is written. `doubles-with-clock` leaves this timer out of those it gives to Emacs, as it does `doubles-answer`.
   - `doubles-response`, the text of a whole response with a status, a body, and lines of header. `doubles-answer` uses it, and it takes the place of `start-test--whole-response`.
   - `doubles-models`, a variable with the response to a request for the list of models. Its value is today's list. (**IO-118: OpenAI-style raw API list of models**, Format.)
   - `doubles-sent`, for each request in order, its connection, its head, and its body. The head is kept again for this. `doubles-requests` and `doubles-lists` stay.
   - `doubles-with-provider` binds `emacs-as-harness--writing` and `emacs-as-harness--writing-timer` to nil, beside what it binds today. In the trial a block that ended with that timer set left it to the next test, whose `writing` events then never came.

2. The nine, on `start-test--call-after-turns` and `start-test--call-awaiting`. `start-test--server`, `start-test--endpoint`, `start-test--call-after-server-turns`, `start-test--call-awaiting-server`, and `start-test--turns-helper` go. (**UC-110: Get the model's answer in a Conversation**, Extensions 1a, 1e, and 3d; **UI-156: The reply where the model provider gives no answer**, cases 2 and 10 to 13; **DD-27: Provider time limit defcustom**.)
   - `raw-api-start-keeps-what-came-of-a-message-cut-off` keeps its 29 cases: 18.3 seconds become 0.3.
   - `raw-api-start-leaves-a-key-the-provider-repeats-out-of-the-reason`: the message is written out in the test, "Bearer " and the key. That the provider got the key is read from `doubles-sent`.
   - `raw-api-start-sends-a-providers-key-to-it` keeps its rows over https, with `doubles-address` bound to an https address. The double has no TLS: they hold that our code sends the same. That a real server gets it over TLS is for acceptance-a-key-goes-only-to-a-server-emacs-trusts, task 8.
   - Four tests assert 0 requests where one was sent: `raw-api-start-ends-as-failed-where-reading-the-answer-fails`, `…-where-the-end-of-a-connection-or-of-its-time-fails`, `…-where-watching-the-connection-fails`, and `raw-api-start-leaves-the-key-out-of-an-error-as-the-answer-is-read`. The server's mode `raw` never wrote down the request. The number becomes 1. Say so in the commit's message; it is the one assertion that changes.
   - `raw-api-start-ends-as-failed-where-watching-the-connection-fails` stands in for `process-status` around the block, and the double's own stand-in lies inside it, so its error never came. It stands in for `doubles--status` in place of that.
   - Their limit is 5 seconds, in `start-test--wait-until`; pass it to `doubles-run-until`.
   - Breaks: "Basic" for "Bearer" in the Authorization header (`…-sends-a-providers-key-to-it`, `…-leaves-a-key-the-provider-repeats-…`); the time limit not started again with what comes (`raw-api-start-waits-while-the-provider-says-it-is-there`); the key not replaced in `emacs-as-harness--without-key` (`…-leaves-a-key-…`, `raw-api-start-shows-no-key-the-providers-message-repeats`, `…-as-the-answer-is-read`); the connection not deleted as a request ends (the other three with an injected error). For `…-keeps-what-came-of-a-message-cut-off`, a message cut off kept without its mark.

3. The five tests of `start-test--invoke`, and `raw-api-start-returns-before-the-answer`. (**UC-107: Inspect a project read-only**, Main success scenario steps 1 and 2; **UC-110: Get the model's answer in a Conversation**, Main success scenario step 4 and Extension 1a; **ADR-5: Send provider requests asynchronously**, Decision.)
   - `start-test--invoke` gives the session_id and the body. It ends once `emacs-as-harness--requests` is empty, within 5 seconds.
   - `raw-api-start-keeps-non-ascii-content`: the response has "café — é" written out, and does not echo.
   - `raw-api-start-returns-before-the-answer`: a response of half a second, then the answer. Its first assertion comes before the clock moves.
   - Break: a Content-Length one too small. `…-with-agents`, `…-without-agents`, and `…-keeps-non-ascii-content` fail for it on the server. For the other three, the reason of an HTTP error without its status, and an answer that is not appended.

4. The tests of `start-test--call-breaking`, `start-test--call-with-pieces`, `start-test--call-in-steps`, and `start-test--call-while-held`, ten in all. (**BR-87: A model's message counts only once it is whole**, Rule; **IO-133: The events an Extension can follow**, the paragraph on the writer; **BR-88: A provider's key goes to that provider alone**, Rule and Example 3.)
   - The first two give a list that ends, or ends with `hold`. The function they call gets the Conversation and the events; a body is read from `doubles-requests`.
   - `start-test--call-in-steps`: the response is `hold` alone, and the test gives each step with `doubles-output` over the connection of the request the step belongs to, as `doubles-sent` has it. "end" is `doubles-end`. After each, 0.35 seconds pass on the clock, as today.
   - `raw-api-start-shows-a-message-as-it-is-written` has a loop of its own on `accept-process-output`, of 5 seconds, and a step it asks for by a file. In the trial that step never came, the loop ran out, and the test passed all the same. *Do* give the step with `doubles-output` and wait with `doubles-run-until`, which fails where nothing comes; and stop the Conversation before the 0.1 second of the `writing` timer is over.
   - `raw-api-start-keeps-what-came-of-a-message-stopped` keeps its eight cases, and Git, until task 13.
   - Their limit is 5 seconds.
   - Breaks: a Content-Length one too small (`raw-api-start-sends-what-came-of-a-message-cut-off-with-the-next`); the connection not deleted (`…-of-a-message-stopped`); "Basic" for "Bearer" (`raw-api-start-shows-a-model-no-key-while-a-request-is-under-way`, whose assertion of the header in the helper stays: the trial left it out, and the break was then not seen); `writing` told at each piece, with no timer (the three of the steps); the transcript taken as written where it was not (the two that cannot be written).

5. `raw-api-start-keeps-what-came-as-emacs-is-quit`. (**UC-110: Get the model's answer in a Conversation**, Extensions 1e and 3b; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.) It still starts an Emacs for each of its two cases, since `kill-emacs` and a signal end the one they come to. That Emacs loads test/doubles.el, and its script runs in `doubles-with-provider` with a response held open. Its wait for the three messages goes to `doubles-run-until`, 10 seconds; the wait to be ended stays in real time. Tried: the same status, transcripts, and nothing told, in 0.3 seconds a case. Break: `emacs-as-harness--quit` not on `kill-emacs-hook`.

6. The ten tests of `start-test--call-with-list`. (**IO-118: OpenAI-style raw API list of models**, Format, Each field: context_length, and the paragraph on when it is sent; **BR-88: A provider's key goes to that provider alone**, Rule.)
   - The helper takes the response to the list as step 1 has it, and binds `doubles-models`. No second server: a connection to another address is an error of the block, which holds for every row that nothing went elsewhere. The redirect names an address of its own for this.
   - The 16 rows of `raw-api-context-length-comes-only-from-a-good-list` stay, 14.2 seconds become 0.4; so do the four of `raw-api-a-list-is-read-no-further-than-its-bound`. A body or a head with no end is a text past the bound of 2000 bytes, then `hold`. On the server it came in many reads; give it in three texts, so that the bytes are counted over reads.
   - `raw-api-a-model-reads-no-key-the-list-under-way-repeats`: each answer comes after half a second, as with the server, so that the list is under way as the Tool looks.
   - Their limit is 5 seconds.
   - Breaks: "Basic" for "Bearer" (`…-comes-only-from-a-good-list`); the time limit not started again (`raw-api-a-list-that-keeps-coming-is-read-past-the-time-limit`); the bound not looked at (`…-no-further-than-its-bound`); a Content-Length one too small (`raw-api-a-key-in-the-models-answer-stays-as-it-came`); the list asked for before the message and waited for (`raw-api-nothing-waits-for-the-list-of-models`); an error in the list handed to what ends the Conversation (the two of a fault); the list asked for again after a Tool (`raw-api-asks-for-no-list-after-a-tool`, `raw-api-conversation-gives-how-much-of-the-context-it-takes-up`).

7. The two tests of `start-test--timers-writing`, its seconds passed on the clock. (**BR-88: A provider's key goes to that provider alone**, Rule and Examples 2, 3, and 5.) Break: the reader closed over as it is, and not by a symbol, in `emacs-as-harness--http-request`. See both fail for it on the server first; where they do not, tell the foreman.

8. `views-show-thinking-and-a-message-as-the-provider-gives-them`, in emacs-as-harness-views-test.el, 0.8 seconds. It is the one test in another file with the server, and gives steps as those of step 4 do. Its limits stay, 3 seconds a step. (**UI-173: The view of one Conversation**.) Break: a piece not told of until the message is whole.

9. How to write tests here, the heading on the doubles: a response in parts, `doubles-models`, and `doubles-sent`, with one example, run. Test doubles in Emacs Lisp: the three traps of the trial, namely the timer that held the response, the `writing` timer left to the next test, and a stand-in around the block that the double's own hides.

10. Run `elk test` and `elk test-4x`. Write into the commits' messages the time of the 38 before and after, run by themselves. About 103 seconds less are expected over the four processes, and so 26 of the run. Where they save less than 85, stop and tell the foreman.

## Known, and left

- `start-test--script` and raw_api_server.py stay for raw-api-request-test.el, task 4, and for the third acceptance test.
- The double gives a text in one read, however long. No test here asks for more; one that does gives it in parts.
