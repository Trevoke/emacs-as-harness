---
carried-out: eaa8399 1d196df af66144 c5532bc
---

A connection dropped while its host is looked up is closed once the lookup ends. And no test of raw-api-request-test.el starts the Python server, but for the seven on certificates.

## What was looked at first

**The test that fails now and then: it is a fault of the package.** Run in GNU Emacs 31.1 on 2026-12-31.

- `emacs-as-harness--http-request`, where a request ends or is dropped while its connection still opens, cannot delete the connection (HTTP clients for Emacs, "Deleting a connection that is still opening can hang Emacs"). It leaves that to the connection's sentinel. But Emacs calls no sentinel where a name is not found: the status goes from `connect` to `failed`, and nobody is told. A refused connection does tell it.
- So the dead connection stays in `process-list` for as long as Emacs runs. This came each time it was tried, a request for `no-such-host.invalid` dropped at once, with the ordinary name service and with one that does not answer. **ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision, has the connection closed when the request ends.
- `raw-api-request-tells-provider-cannot-be-reached` asks for that host with a limit of 1 second. Names were looked up in 0.2 to more than 4 seconds. Where it takes more than 1, the request ends by its limit, and the connection is left. With a name service that does not answer, set for that one Emacs, the test failed with the very words "the request leaves no process".
- The test is hasty as well: it rests on the name service being quicker than a second. On the double it no longer does.

**The move.** The additions of task 3 and the file's helpers stood in for, on a copy. Of the 36 tests with the server, or a socket of their own, 32 passed as they stand; the certificates are not among the 36. Step 6 names those that need more, some of them to be able to fail. The 36 took 58 seconds, and take about 1. Four breaks, each on the server and on the double, failed the same tests of those 32: the first four of the table in step 5. The other breaks named here are still to be seen.

## Steps

Three commits: steps 1 and 2, the mend; steps 3 to 6; step 7.

1. test/doubles.el gets `doubles-fail`, which lets a connection not open: its status becomes `failed`, and its sentinel is told only where the caller gives an event, "failed with code 111\n" for a refused one. With no event it is a name that is not found. Both were compared with real ones. A test in test/doubles-test.el holds the two.

2. The mend, test first. (**ADR-14**, Decision; **UC-110: Get the model's answer in a Conversation**, Extensions 1a and 1b; HTTP clients for Emacs, "Deleting a connection that is still opening can hang Emacs".)
   - A test in raw-api-request-test.el, on `doubles-with-connections`, for a request dropped and one that reaches its limit, each while the connection opens. Then the name is not found, the connection is refused, or it opens. 1.5 seconds later no connection and no timer is left, none was deleted while its status was `connect`, and nothing was sent. Today the two rows of the name not found fail. A row where it goes on opening holds that it is let be.
   - In `emacs-as-harness--http-request`, a connection left to open is looked at each second, by a timer of its own, until it is no longer opening. It is then deleted and the timer cancelled; the sentinel does the same at once where it is called. The condition for "still opening" stays the one that is there. This mends an encrypted connection too whose server closes it before the handshake ends, which calls no sentinel either.
   - `raw-api-request-ends-where-harness-is-unloaded` fails with the mend as it stands, since it looks at the timers after 0.8 seconds, while the look is still due. It waits until no connection of the harness is left, for 5 seconds at most, and its exception for connections with the status `failed` goes. Tried, and it passed 3 times of 3.
   - HTTP clients for Emacs, the same heading: a name not found calls no sentinel, with the lines that show it and their output, run.
   - Run `raw-api-request-deletes-no-connection-still-opening` and `raw-api-request-leaves-nothing-where-dropped` on the server, before they move: they passed with the mend tried.

3. The double calls a filter and a sentinel with the match data saved, as Emacs does. Without it `raw-api-request-keeps-match-data` fails on the double for a fault that is not ours. See it fail.

4. The helpers: `raw-api-test--call-with-server` on `doubles-with-provider`, its first argument the responses, and `raw-api-test--record` from `doubles-sent`. `raw-api-test--wait-until` moves the clock; it gives nil at the end of its seconds, as today, since some tests wait for nothing to happen. The seven on certificates, and they alone, keep the server under another name of the helper. (Test doubles in Emacs Lisp, "The doubles, tried on the suite".)
   - The limit of `raw-api-test--send` stays: 4 seconds more than the provider's, 10 at most. The others give their own: 4, 5, or the time to let pass.
   - `raw-api-test--send` keeps its three assertions that no connection, timer, or request is left. The double's own timers are none left by the harness: a response is dropped with its connection (task 3, step 1).
   - The file gets `(require 'ert-x)`, which `raw-api-request-counts-no-time-for-the-key-functions-question` uses and only another file loaded.

5. These 27 pass once the helpers are there, those not named in step 6, all cases kept. Check with the breaks, before and after, as in task 3:

   | Break | These fail, on the server and on the double |
   |---|---|
   | a Content-Length one too small | `raw-api-request`, `…-asks-for-pieces-by-the-setting`, `…-offers-the-enabled-tools`, `…-runs-beside-others`, `…-sends-messages-as-they-are`; on the double nearly all |
   | "Basic" for "Bearer" | `…-asks-nothing-of-another-machine-for-the-key`, `…-has-the-key-where-the-project-is-gone`, `…-takes-no-key-to-a-proxy`, `…-takes-no-key-where-a-redirect-leads` |
   | the key not replaced in `emacs-as-harness--without-key` | `…-leaves-the-key-out-of-the-provider-message`, `…-reads-what-a-response-may-leave-out` |
   | the connection not deleted as a request ends | 24 of the 32, nearly all that go through `raw-api-test--send` |
   | the match data not saved around the answer | `…-keeps-match-data` |
   | a connection deleted while it opens | `…-deletes-no-connection-still-opening` |
   | the function called again where it signals | `…-ends-once-where-its-function-signals` |

   - `raw-api-request-runs-beside-others`: the five responses are "a" to "e" in turn, in place of an echo, and the five bodies are looked at too, so that each request is seen to get its own.
   - `raw-api-request-follows-no-redirect` and `…-takes-no-key-where-a-redirect-leads`: the redirect names another address, to which a connection is an error of the block.

6. These need more than the helper:
   - `raw-api-request-tells-provider-cannot-be-reached`: `doubles-address` is bound to each endpoint, and `doubles-fail` refuses the first and does not find the second. No name is looked up. The limit of 1 second stays: the lookup ends at once, and the user is told within it. Break: the status `failed` not looked at each second.
   - `raw-api-request-time-limit-starts-again-with-whatever-comes`: it takes the time inside the block. The four rows stay. Break: the time limit not started again; `raw-api-request-stopped-between-two-parts-leaves-nothing` is seen to fail with the connection not deleted.
   - `raw-api-request-drops-reply-after-time-limit`: the server's file that says it replied has no like. The test looks that the connection is closed at the limit, then lets the 2 seconds pass in which the answer was due. Break: a request that ends without its timers and its connection dropped.
   - `raw-api-request-leaves-nothing-where-dropped`: `working` waits for a request in `doubles-sent`. Its stand-in for `run-at-time` also meets the double's own timers of 0 seconds, so that `come` would be set before anything came: it lets those of the double through. Break for each of the three moments: the connection not deleted; for `come`, the function called though the request was dropped.
   - `raw-api-request-ends-once-where-server-does-not-read`: no socket. A stand-in for `doubles--send` lets 1.5 seconds pass and then signals "Output file descriptor of emacs-as-harness is closed", which is what `process-send-string` was seen to do once a timer had deleted its connection. That Emacs runs timers while it sends stands in HTTP clients for Emacs, "A server that does not read stops Emacs while the request is sent". Break: `ended` not looked at; it fails for it on the socket today.
   - `raw-api-request-uses-no-proxy`, `…-takes-no-key-to-a-proxy`, and `…-sends-no-stored-credentials`: the url library itself runs over the double, its sentinel, filter, and stored credentials included; tried, and all assertions passed. The proxy's address is another than the endpoint's, 127.0.0.1:2, or a request to it would look like one to the endpoint. Then a connection to it is an error of the block. Break: the client connects where `url-proxy-services` says.
   - `raw-api-request-counts-no-time-for-the-key-functions-question`: the 1.2 seconds its question is open pass by `doubles-advance`. Break: the time limit set before the key is asked for.

7. How to write tests here and Test doubles in Emacs Lisp: `doubles-fail`, and the match data.

8. Run `elk test` and `elk test-4x`. Write into the commits' messages the time of the 36 before and after, run by themselves. About 57 seconds less are expected over the four processes, and so 14 of the run. Where they save less than 45, stop and tell the foreman.

## Known, and left

- The seven on certificates, 20 seconds: task 8. They are `raw-api-request-checks-certificates`, `…-asks-nothing-about-insecure-connection`, `…-uses-only-certificate-user-accepted`, `…-ends-where-connection-check-fails`, `…-leaves-slow-connection-alone`, `…-sends-no-key-to-a-server-emacs-does-not-trust`, and `…-sends-the-key-once-where-connection-never-opens`.
- `raw-api-request-ends-where-harness-is-unloaded` starts an Emacs of its own, with a socket in it. Unloading can only be tried in an Emacs that is then thrown away.
- raw_api_server.py keeps modes that no test uses any more, until the third acceptance test is there.
