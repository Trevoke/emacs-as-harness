---
carried-out: 9fb50ce
---

The time limit of a request to a model provider starts again with whatever comes of the response. It rests on `docs/knowledge-base/emacs-http-clients.org`, headings "What ends an HTTP response", "An error in a filter, a sentinel, or a timer" and "Where a key shows that a response repeats", and on `docs/knowledge-base/writing-tests.org`, headings "Seeing a test fail" and "Waiting".

Steps 1 to 3 were tried on a copy of 4501aa9, together with the next task: four lines are for this one. The tests of requests, of Conversations with a server, of transcripts, and of the view passed there; those of commands, of Worktrees other than forks, and of the list were not run.

What the copy did with a limit of 2 seconds:

| What the server sends                        | Now              | On the copy             |
|----------------------------------------------|------------------|-------------------------|
| nothing                                      | ended at 2.0 s   | the same                |
| 6 bytes, one each 0.8 s                      | ended at 2.0 s   | the answer, at 4.9 s    |
| a status line at 0.5 s, then nothing         | ended at 2.0 s   | ended at 2.5 s          |
| "100 Continue" each 0.9 s, then the answer   | ended at 2.0 s   | the answer, at 4.5 s    |
| half of the body until 1.6 s, then nothing   | ended at 2.0 s   | ended at 3.6 s          |
| status 500 and half of its body, at 0.1 s    | 500, at 2.0 s    | 500, at 2.1 s           |
| a byte each 0.7 s, stopped at 1.5 s          | ended in 0.1 ms, no timer left | the same  |

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `timer-set-time` with `timer-activate` moves a timer that is there. It makes no function anew, so nothing comes within a timer's reach that is not there now.
- The timer that runs each second could count the limit too, and save a timer. Not taken: held up for 4 seconds, Emacs ran it four times before it read the answer that waited, and a limit of 2 seconds ended a request whose answer was there.

## Steps

1. In `emacs-as-harness--http-request`, the filter moves the timer of the limit to `seconds` from now, whenever bytes come, before it reads them. (**DD-27: Provider time limit defcustom**, "anything that comes starts the time again".)
   - Any byte of the response counts: a status line, a header, a 1xx response, the frame of a chunk, a part of the body.
   - Looking up the host, connecting, the handshake of an encrypted connection, a connection made anew, and sending the request do not: none of that is of the response. The time runs from the start of the request until the first byte.
   - The timer that is moved is the one of the limit, not the one of each second. After the end of a request no bytes are read, so nothing sets a timer again; keep the order as it is, in which the end takes the filter off.

2. What the user is told stays: 'no answer in [seconds] seconds', also where a part of the response had come, since no part of the model's message was shown. (**UI-154: The reply where the model provider gives no answer**, case 4; **UC-101: Get the model's answer in a Conversation**, Extension 1a.) A status other than 2xx is told as now, with what came of its body.

3. The request for the list of models goes the same way, and gets no code of its own. (**DD-27**, "a model provider's response to one request"; **IO-118: OpenAI-style raw API list of models**, the paragraph on the writer: at most 4 MiB.) The message does not wait for it, and a stop leaves it, as now.

4. The docstring of `emacs-as-harness-provider-seconds` says what the user sets: how many seconds to wait while nothing comes of a provider's response. It names the Tools' operations too, which keep a limit that nothing starts again. (**DD-27**; **BR-44: A Tool's operation ends once, and in time**, Rule.) Change nothing in `emacs-as-harness--call-tool`.

5. `test/raw_api_server.py` gets a mode that sends the texts it is given, with a pause after each, both to a POST and, where the test sets it, to a GET of the list. Tasks 4 to 8 need it too.

6. Write these tests, and no more, each seen failing first where the behaviour is new. A limit of 1 second, and pauses well under it, so that a slow machine does not decide:
   - A table: a body that comes in parts for longer than the limit is answered; so is one after several 1xx responses; a status line alone, and half of a body, end with 'no answer in 1 seconds', later than the limit after the start. (**DD-27**; **UI-154**, case 4.)
   - A stop between two parts: the request is gone at once, no timer and no process is left, and what the server sends later changes nothing. (**UC-101**, Extension 3d.) It passes already; see it fail with the timer moved also after the end.
   - The list of models, in parts for longer than the limit: its context_length is known. (**IO-118**, Each field: context_length.)
   - `raw-api-request-drops-reply-after-time-limit` covers silence, and `raw-api-request-ends-once` a limit that passes after the end. Leave both, and cite **DD-27** over them.

7. Add to `docs/knowledge-base/emacs-http-clients.org` a heading on a time limit that starts again: the two ways above; what the timer that repeats did as Emacs was held up; and that 20,000 moves of a timer, among 15 others, took 0.54 s in an Emacs whose code was not compiled, 0.37 s of it garbage collection.

8. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## Known, and left

- A server that sends a byte now and then holds a request for as long as it likes. For a message, the user sees the time go on, and stops it. For the list of models, the 4 MiB are the only end: one connection stays open until then, or until Emacs or the harness is unloaded, and the status line lacks the total. Nothing waits for it.
- After the computer slept for longer than the limit, the request may end as it wakes, as it does now.
- The words on this setting in `QA.org` and `site/` are in task 9.
