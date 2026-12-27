---
carried-out: 1416d84
---

The harness asks for the response in pieces, and keeps what came where they break off. It comes after epic-7-story-2-task-4b.md, its step 9 with it: without that, a server that sends an empty finish_reason with each piece has its first piece taken for the answer. It rests on `docs/knowledge-base/openai-style-streaming.org`, headings "The end", "Errors after status 200" and "Signs that the server is there"; on `docs/knowledge-base/emacs-http-clients.org`, headings "An error in a filter, a sentinel, or a timer", "Where a key shows that a response repeats" and "A time limit that starts again"; and on `docs/knowledge-base/writing-tests.org`, headings "A table of faults", "Waiting" and "Leaving nothing for the next test".

All of it was tried, but for the context-used in step 5 and what TRF-97 brought later: the finish_reasons that cut a message off. It was tried on a copy of be6ddc0 with task 4b in it: some 60 lines. The tests of requests, Conversations, forks, the view, and the core passed there, but for the changes that step 9 names; the six end-to-end tests passed against a real server that was asked for pieces. Those of commands, Worktrees other than forks, and the list were not run. What was seen there:

| What the server did, with a limit of 1 second | What became of it |
|---|---|
| text, finish_reason, usage, [DONE] | the answer, with its tokens; at [DONE], also where the connection stays open |
| the same without [DONE], held open | the answer, once the second was over |
| text and finish_reason, then a reset connection | the answer, tokens not known |
| text, then the end, or a reset connection | cut off: the connection ended |
| text, then silence | cut off: nothing came for 1 seconds |
| text, then an error | cut off: the provider's message |
| text, then an event out of its form | cut off: unreadable answer |
| nothing but the header, then the end; silence; an error | no answer: unreadable answer; no answer in 1 seconds; the message |
| a Tool request, its finish_reason one byte short | cut off; no Tool called, nothing asked, one request sent |
| a whole Tool request, then a response cut off | one Tool called; the second message cut off |
| JSON, whole, though asked for pieces | the answer |
| JSON, whole, with text and an error in its choice | cut off: the message |
| status 500 with Content-Type text/event-stream | HTTP 500: the message |
| comments alone for longer than the limit, then text | the answer |
| pieces for 2 seconds, Emacs busy for 2.5 of them | the answer |

A response with text and a Tool request, some 500 bytes, was cut at each of its bytes, sent until the connection's end, by length, and in chunks. It became whole at the byte that ends the event with the finish_reason, and at none before.

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `url` hands a response on only once it is whole, and `plz`, which can hand on parts, needs curl: **ADR-14: Send provider requests with an HTTP client of the harness's own** stands.
- What is there does nearly all: `emacs-as-harness--http-request` ends a request once, holds its reader by an uninterned symbol, and moves the limit; `emacs-as-harness--add` writes a message, and says so where it cannot; task 3 made a cut-off message known everywhere.

## How it fits together

- The reader of pieces is made by `emacs-as-harness--raw-api-request`, for each request, and is the only place where what comes is kept. Nothing else reads it before the request has ended.
- `emacs-as-harness--response-reader` takes the frame off and feeds it. `emacs-as-harness--http-request` hands it through, and stays the one that ends a request, once.
- As the request ends, one function, the one that is there now, asks for the message, once, and either hands on an answer or a reason, with what came. (**BR-87: A model's message counts only once it is whole**, Rule.)

## Steps

Nothing asks for pieces before step 7, so each step before it can be tried with the harness as it is.

1. The mock server, `test/raw_api_server.py`, gets a mode for responses in turn, each given as raw text and as what follows it, so that each kind of break is made and not hoped for:
   - "close": it ends the connection at once.
   - "hold": it waits until the client has ended the connection, by reading from it. Silence is then sure, however slow the machine; only the harness's own limit takes time.
   - It records each request's body, as the mode "turns" does.
   - Where the pieces are parted in transit needs no server: the tests of the reader split at each byte. No way for a reset connection: bytes not yet read may be lost with it, so what the harness gets would be chance. The sentinel takes it as an end, as the trial showed.

2. `emacs-as-harness--response-reader` can be given a reader of pieces. Where the status is 2xx and Content-Type is text/event-stream, in any case and with whatever follows it, the bytes of the body go there as they come, without the frame of the chunks, and are not kept. (**IO-125: OpenAI-style raw API response in pieces**, Format.)
   - What that reader gives as ended ends the response, also where the body has more: after [DONE] the harness does not wait for the connection's end.
   - The end of the body, by any of the three ways a body ends, and the connection's end in the middle of a chunk or before the length, are the end for it.
   - The time limit gives `late`, a bad chunk size `unreadable`. In both, and only there: where the reader says that the message is settled, as whole or as out of tokens, that comes in its place. (**IO-125**, "The message is whole once a finish_reason or [DONE] has come"; **BR-87**, Rule.)
   - Any other status, or another Content-Type, is read as now, whole. (**IO-124: OpenAI-style raw API interaction messages**, Each field: stream, "is read as one that was not asked".)

3. `emacs-as-harness--http-request` takes the reader as one more optional argument and hands it on. The request for the list of models gives none, whatever Content-Type comes back, and keeps its 4 MiB. (**IO-118: OpenAI-style raw API list of models**.) Nothing else in this function changes: the filter, the limit that moves, the single end by a timer of 0 seconds, and the stop stay as they are. (**DD-27: Provider time limit defcustom**; **ADR-5: Send provider requests asynchronously**.)
   - The key: the reader of pieces is an uninterned symbol, and what is closed over holds it by name, like the reader and the outcome now. Never close over the message, or a part of it, before the request has ended. (**BR-88: A provider's key goes to that provider alone**, Rule and Example 3.)

4. As the request ends, in `emacs-as-harness--raw-api-request`:
   - The message is what `emacs-as-harness--response-content` gives of a whole body, or what the reader of pieces has.
   - It is whole where the reader says so, or where the body is in its form, has no error, and its finish_reason does not have it cut off. Then the answer goes on as now.
   - Otherwise something came where there is text, thinking, or a part of a Tool request; a role alone, or empty strings, are nothing. (**UC-101: Get the model's answer in a Conversation**, Extension 1e, "once part of the model's message has come".)
   - The reason, by **UI-156: The reply where the model provider gives no answer**. Where something came, case 11: 'the connection ended' for the end; 'nothing came for [seconds] seconds' for the limit; the error's message, without the key, by what task 4b made; 'the provider broke it off' where it says so without an error; 'the model ran out of tokens' where it did, whatever came after, an error, the end, or the time limit; 'unreadable answer' otherwise. Where nothing came, as now, case 12 for an error, and case 13, 'the provider broke it off'.
   - Where something came, the function for no answer is called with a second argument: the message, with its text or nil, its thinking, and `cut_off`, and with no Tool request; with it goes the usage, where the response gave one. Where nothing came it is called with the reason alone, as now; many tests stand in for it with one argument.
   - A whole response that is cut off goes the same way, so this step can be seen without pieces: with an error in its choice, with a finish_reason by which the provider broke off, and with "length". What step 9 of task 4b left for now ends here: text with "length" is no longer an answer, and what came with the others is no longer dropped. (**IO-124**, Each field: error and finish_reason.)

5. The Conversation, in `emacs-as-harness--agent-loop`: with a message that was cut off, add it by `emacs-as-harness--add`, and then fail as now. (**UC-101**, Extension 1e; **IO-121: Canonical transcript message encoding**, Each field: cut_off, and the paragraph on the writer.)
   - First written, then told, by the one event `failed`. (**IO-116: The events an Extension can follow**, the paragraph on the writer.)
   - Where it cannot be written, `emacs-as-harness--add` has told so, and the Conversation waits; do not fail it then. (**UC-101**, Extension 3b.)
   - A message of which only a part of a Tool request came is added with neither text nor thinking: the view says "Cut off here.", the transcript has the drawer, and the next request leaves it out. (**BR-87**, Example 1.)
   - The context-used is what this response gave as its usage, and not known where it gave none. After "length" it is mostly known, since the usage was waited for; after a connection that ended it is not. (**IO-117: What an Extension can do with a Conversation**, Each field: context-used, "of the last response"; **IO-124**, Each field: usage; **IO-125**, "after the finish_reason "length" too, waits for the usage".)

6. The reply, in `emacs-as-harness--shown`: 'The answer was cut off: [reason].' where the Conversation failed and its last message is one that was cut off, and the words there are now otherwise. It needs no new place to keep that. (**UI-156**, case 11.) `emacs-as-harness-views--reply-p` knows this beginning too, or the reply counts as a line that folds. The notice stays 'No answer: [first message] ([reason])'. (**UI-70: The notice that a Conversation has its answer, or gets none**, case 1.)

7. `emacs-as-harness-streaming`, true by default, for all providers alike; its docstring says to turn it off for a provider that refuses to be asked. Where it is true, the body has `stream` true and `stream_options` with `include_usage` true, and neither otherwise. (**DD-26: Streaming defcustom**; **IO-124**, Format and Each field: stream.) It is read as each request is made. A response in pieces that was not asked for is read all the same: that takes no code.

8. A stop stays as it is until task 6: it drops the request with what came, in each state, also while the usage is waited for, after "length" too, and writes nothing. (**UC-101**, Extension 1b.) An error of the harness's own does the same. (**UC-101**, Extension 3d.) Change neither here.

9. Every Emacs of a test or a trial has a throwaway HOME, set before it starts, and each new test binds `emacs-as-harness-worktree-root`, as it binds `emacs-as-harness-session-root`: a run wrote into the user's own `~/.emacs.d`. (`docs/knowledge-base/writing-tests.org`, "What a HOME of the test's own moves".)

   Write these tests, and no more, each seen failing first.
   - The reader of a response with a reader of pieces: a message with text and a Tool request, cut at each byte, and there ended, or late; until the end, by length, and in chunks. Whole from the byte that ends the event with the finish_reason, and never before. Rows: a bad chunk size before and after that byte; Content-Type in capitals and with a charset; text/event-stream with status 500; JSON with a reader of pieces given.
   - A table of Conversations, with the server of step 1, from the table at the top: for each the status, the reason, what is shown, the events, what the Tools were called with, how many requests were sent, and the drawer in the transcript. Further rows: text, "length", usage, [DONE], where the context-used is known; text and "length", then an error; the same, then held open, where the reason is the tokens and not the time; a whole Tool request and "length", where no Tool is called; thinking and "length", an answer; text and "abort"; "abort" alone; and whole responses with text and "length", and with text and "abort". The rows held open have a limit of 1 second; there are four. Among them a request to set a variable, which asks: cut one byte early, there is no question, and the variable is as it was. (**BR-87**, Example 1; **BR-17: User source state changes only by a change the user approved**.)
   - After one that was cut off, a further message: the request has the text that came, once, and the new message. (**BR-87**, Rule.)
   - The limit: comments alone, for longer than the limit in all, with a pause of a third of it, then the answer. (**DD-27**.)
   - A stop while text comes, and while the usage is waited for: waiting, one event `stopped`, nothing written, no request and no timer left. Task 6 changes this test.
   - The transcript cannot be written as the message is cut off: the Conversation waits, and the reply says so; a further message writes both.
   - The key, by `start-test--timers-writing`, in: a text with more to come; half a line; a chunk half come; a whole message whose usage is waited for; an error in a piece. None is written with timers and requests; the reason has [key]; the text that was kept has what the model wrote. (**BR-88**, Rule and Examples 2, 3, and 5.)
   - The body with the setting true, and nil. The bodies expected by `raw-api-request-sends-messages-as-they-are` and `raw-api-request-offers-the-enabled-tools` are written for nil; bind it there.
   - A row for the reply in the table of `views-fold-the-lines-between-messages-once-the-answer-is-there`.
   - Five tests of raw-api-start put a reader of their own in place of `emacs-as-harness--response-reader`, by a function without arguments: let `start-test--call-with-reader`, and what the others do by hand, take any.
   - No test for time, and none in which Emacs is kept busy.

10. The end-to-end tests ask for pieces from here on, as the default is true. Let one of the two requests in `provider-answers-two-requests-at-once` be made with the setting nil, so that both ways are seen, and let its function for no answer take a second argument. The others stay.

11. Knowledge base, `emacs-http-clients.org`, "How a model server sends a response in pieces": reading 20,000 pieces, each in a chunk of its own, takes 1.9 s, not compiled, 0.7 s of it for the pieces; given 64 KiB at a time, that is less than 0.1 s for each; and that a reset connection can lose what was not read yet.

12. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## What differs for the user until task 8

- An answer still shows all at once. It can come a moment later than its last word, while the usage is waited for: until [DONE], or, with a server that sends none and holds the connection, until the time limit.
- A long answer no longer meets the time limit: each piece starts it again, and so does a sign that the server is there. A server that sends such signs for ever is ended by a stop alone.
- An answer for which the model ran out of tokens stood as whole until now; it has "Cut off here." and that reason, and no Snapshot.
- An answer that breaks off is no longer lost: its text and thinking stand there with "Cut off here." and the reason, and the text goes to the model with the next message. A fork cannot begin there.
- A stop still keeps nothing. Task 6.
- A provider that refuses to be asked for pieces says so as an HTTP error, and `emacs-as-harness-streaming` is to be set to nil. The words in QA.org and on the site come with task 9; tell the user of the setting before then.

## Known, and left

- In a response of which nothing came but its header, 'unreadable answer' is said where the connection ended. **UI-156**, case 3; case 11 has 'the connection ended' only where part of the message had come.
- A provider that sends pieces with another Content-Type gives an unreadable answer. No source shows one.
- A response with status 200, Content-Type text/event-stream, and a bare JSON error in place of pieces gives 'unreadable answer'. The provider's words are not read out of it.
