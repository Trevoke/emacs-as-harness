---
carried-out: dbdc68f, e5cbf01, 1ef7dcf
---

The status line ends with how much of its model's context the Conversation takes up, and how much that context holds. The second is asked of the model provider, by a request the harness did not send before.

It comes after epic-6-story-1-task-4.md, whose function for the header line it adds to. It rests on `docs/knowledge-base/emacs-http-clients.org`, headings "A request over a connection of its own", "What ends an HTTP response", "An error in a filter, a sentinel, or a timer", and "Where a key shows that is put into a request as it is sent"; on `docs/knowledge-base/emacs-test-tools.org`, heading "A real server for the end-to-end tests"; and on `docs/knowledge-base/writing-tests.org`, headings "Leaving nothing for the next test", "Waiting", and "A change to what the harness does of its own accord".

Steps 1 to 6 were tried on a copy of ee58c79: about 60 lines without citations. A server that answered well, slowly, too late, with 401, 500, a redirect, nothing, no HTTP, or odd JSON was tried with two messages each: the answers came in the same time, nothing was said, and the key was in no message, transcript, or value read.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- The harness's own HTTP client has the certificate rules, the time limit, and the held key, so the new request goes through it. url is not used, for the reasons of **ADR-14: Send provider requests with an HTTP client of the harness's own**.
- `file-size-human-readable` with `si` writes 18204 as "18k", 524288 as "524k", and 1048576 as "1M".

## Steps

1. `emacs-as-harness--http-post` also sends a GET: where its body is nil, the first line says GET, and there is no Content-Type and no Content-Length. It is renamed `emacs-as-harness--http-request`, in the tests too. Nothing else in it changes. (**IO-110: OpenAI-style raw API list of models**, Format; **ADR-14**, Decision.)

2. One function asks for the list of models, with the provider and the key that is already held. (**IO-110**, the paragraph on when it is sent; **UC-100: Get the model's answer in a Conversation**, Main success scenario step 1.)
   - A variable keeps, by endpoint and model, the context_length; nil where a response came that did not give it; and a mark while the request is under way. Any of the three means: do not ask. So two Conversations at once send one request.
   - Where the request ends with a body or an HTTP status, a response came, and it is not asked again while Emacs runs. Where it ends as unreachable, late, untrusted, insecure, or unreadable, the entry goes, and a later message asks again.
   - `emacs-as-harness--failure` is bound to `ignore` around it. An error in it then fails no Conversation and says nothing. (**UI-145: The reply where the model provider gives no answer**.)
   - The variable holds no key, and neither does the function that takes the outcome. (**BR-56: A provider's key goes to that provider alone**, Rule and Example 3.)

3. `emacs-as-harness--raw-api-request` calls it right after it has sent the message's own request, inside the same checks. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule; **UI-146**; **IO-110**, "never before that message may be sent".)
   - There the address is good, the user has agreed, the key function was called, and the Conversation was not stopped meanwhile. The key function is not called a second time, so it asks nothing twice.
   - The function still returns what stops the message's own request, not the other's.
   - A new optional argument says that this is the first request for a message. The agent loop gives it from the count of requests in its run. The requests after a Tool do not ask again. (**IO-110**, "again with a later message only where no response came".)
   - The request belongs to no Conversation: stopping one does not end it, and does not wait for it. It ends by itself at the time limit, and with `emacs-as-harness-unload-function`, as it is in `emacs-as-harness--requests`. Closing Emacs asks nothing about it.

4. The two numbers are read where the responses are read.
   - context_length: the first entry of `data` whose `id` is the model. Entries that are no objects are passed over, and whatever cannot be read gives nil. (**IO-110**, Each field.)
   - total_tokens: `emacs-as-harness--response-content` gives it as a third value, so the function called on an answer takes a third, optional argument. A `usage` that is missing or odd never makes an answer unreadable. (**IO-111: OpenAI-style raw API interaction messages**, Each field: total_tokens.)
   - Both count only as an integer above 0.

5. A Conversation keeps the total_tokens of its last response, set first of all as a response comes, also one with Tool calls, and set to nil where that response gives none. `emacs-as-harness-conversation` gives it as `:context-used`, and as `:context-total` what is known for the endpoint and model of the Conversation's provider at that moment. (**IO-112: What an Extension can do with a Conversation**, Each field: context-used and context-total.)
   - A stop or a failure leaves both as they are.
   - A resume and a fork have no context-used until their first response. Their context-total is there at once where it is known for their provider; with another provider it is that one's. Nothing is written for this in the transcript.

6. The status line. (**UI-147: The view of one Conversation**, case 6.)
   - The view keeps the two numbers beside the status and its words. The function that makes the header line adds, at the very end, three spaces and '[size]', or '[size] of [total]'. Without context-used there is nothing, also where the total is known.
   - From 1000000000 on, `file-size-human-readable` would write G: there the number is divided by 1000000 and has M.

7. The tests there are.
   - `test/raw_api_server.py` answers a GET of a path that ends in "/models" apart from all else. It counts these in a file of their own, with the path, the header names, the Authorization header, and how many POSTs had come. It does not take a turn's response for it. What it answers, and after how long, the test sets; without that, a list with the model and 524288. Other GETs stay as they are: the tests of the proxy and of stored credentials send them.
   - `start-test--call-after-turns` binds the new variable to nil and, once done, asserts that the list was asked for exactly once, by one connection after the first POST, or not at all where no POST came. So a second one shows in each test that uses it. The other helpers that start a Conversation bind it too.
   - `start-test--fail` puts faults into the one request under way. It stands in for the function of step 2, or the fault hits the wrong request; five tests fail without this.
   - `raw-api-start-keeps-the-provider-it-started-with` and `raw-api-send-asks-again-before-another-machine` stand in for the client. They record the path beside the rest, and expect the POSTs they expect now and one GET of "/models" after the first of them. In the second, none goes while the user says no.
   - `raw-api-conversation-gives-what-a-view-needs` gains the two fields. `raw-api-request-reads-response-split-at-any-byte` gains the third value. Four functions given to `emacs-as-harness--raw-api-request` in `raw-api-request-test.el` and `provider-end-to-end-test.el` take only two arguments, and must take the third.
   - The other tests of `raw-api-request-test.el` do not give the argument of step 3, so they see one request, as now.

8. Write these tests, and no more, each seen failing first.
   - A table of what the server answers to "/models": good; no context_length; "8", 0, -3, 5.7, null; another model's entry alone; entries that are no objects; no JSON; 401 with the key in its body; 500; a redirect to a second server; no HTTP; closed without a word; later than the time limit. For each, with two messages: the answers, the context-total, one GET or two, nothing said but the answers, nothing at the second server, and the key in no message, transcript, or event. (**IO-110**; **BR-56**, Rule; **UI-145**.)
   - While the server holds back the list: the message's answer comes; a second Conversation with the same endpoint and model sends no second GET, and one with another model does; a stop returns at once, and the list is still taken when it comes; `describe_symbol` gives neither `timer-list`, `emacs-as-harness--requests`, nor the new variable with the key. (**IO-110**, "the message does not wait for it"; **BR-56**, Example 3.)
   - No GET where the user does not agree, where the key function fails, and where the Conversation is stopped at the key function's question; and the key function is called once for the first request. The tests for these three cases are there: add the count to each. (**BR-51**, Example 1; **IO-53**.)
   - Through a message with a Tool call, a stop, a resume, a fork, and a resume with another provider: context-used and context-total after each, and one GET for the message with two requests. (**IO-112**, Each field.)
   - A table of the status line: 950, 1500, 18204, 1000000, and 1048576; used alone, both, the total alone; running with its time, and asking with its step. Then a view after an answer shows it. (**UI-147**, case 6.)
   - End to end, no new test: `provider-answers-in-the-transcript` also asserts that context-used is an integer above 0. It says nothing of context-total, which a server may leave out.

9. Add to `docs/knowledge-base/emacs-http-clients.org`, under "Numbers from a provider, and how they are written". Source: GNU Emacs 31.1, local runs on 2026-12-27. Run each again first, and give the code. (**ADR-15**, Decision.)
   - `(file-size-human-readable N 'si)` gives "999", "1k", "1.5k", "10k", "18k", "999k", "1000k", "1M" for 999, 1000, 1500, 9999, 18204, 999499, 999999, 1000000; and "1G" for 1000000000.
   - `json-parse-string` reads 5.7 and 1e30 as floats, and 99999999999999999999999 as an integer.

10. Look at it once in a view, against a server that holds the list back for a second: running, answered, and answered again. (**UI-147**, case 6.)

11. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`, and the end-to-end tests with the real server.

## Inferences

- An HTTP error or a redirect is a response: it is not asked again until Emacs starts anew. What is no HTTP at all is none.
- A context_length that comes after the answer shows with the Conversation's next event, as no event tells of it.
- Two entries of the provider list with the same endpoint and model share one request, sent with the key of the one that was first.
- 0 counts as not known, and so does a number with a fraction.
- Below ten thousand and ten million one digit stays after the point: "1.5k", "1.5M".

## Known, and left

- 999500 to 999999 are written "1000k".
- The client has no limit for the size of a response, for this request as for the others. The time limit ends one that goes on.
