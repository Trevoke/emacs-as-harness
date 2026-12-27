---
carried-out: f9585ba
---

What the harness accepts of a response, whole or in pieces, follows TRF-96 (`docs/proposals/TRF-96.txt`), and an answer without text gets one. It stands between tasks 4 and 5, so that no other task gets a new number. It rests on `docs/knowledge-base/openai-style-streaming.org`, on `docs/knowledge-base/emacs-http-clients.org`, heading "How a model server sends a response in pieces", and on `docs/knowledge-base/writing-tests.org`, headings "A table of faults" and "A test that fails now and then".

Steps 2 to 9 were tried on a copy of be6ddc0. Of 70 tests of requests, four failed, all for what a record now says otherwise; step 11 names them. The reader gave the same for each of 19 forms at every split, from one byte to the whole. It read 20,000 pieces in 0.7 to 0.8 s and an 8 MB line in 0.1 s, not compiled: no slower than now.

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `json-parse-string` can give nil for null, which would make null and left out the same everywhere. Not taken for a whole response: its Tool calls are sent back as received, and a null within them would go back as `{}`.
- `string-blank-p` is spaces, tabs, line feeds and carriage returns, and nothing else: what the record calls no text.
- Emacs has no reader of server-sent events of its own; the package `plz-event-source` has one, for the responses `plz` gets by curl.

## Steps

1. Citations, by a script in one pass over the `*.el` at the root and in `test/`, and over the `:RECORDS:` lines of QA.org alone (two of them), with a word boundary on both sides. Titles, cases, and fields keep their names.

   | From   | To     |
   |--------|--------|
   | UI-154 | UI-155 |
   | IO-49  | IO-123 |
   | IO-113 | IO-122 |
   | IO-114 | IO-120 |
   | IO-115 | IO-121 |

   By hand, the one IO-114 in `docs/knowledge-base/emacs-http-clients.org`. Plans, proposals, `site/` and `site-src/` stay. Search for the five afterwards; the diff changes comments alone. The words quoted in these citations are all still in the new records.

   In the same step, comments that are no citation go: the two lines on `:cut-off` in `emacs-as-harness-views--with-folds`, "Its item begins with a keyword" in `emacs-as-harness-views--insert`, and "No error leaves here" in the reader. In `emacs-as-harness--write` the citation of IO-102, PROVIDER, stands twice in a row; one goes. Write no comments but citations.

2. One function reads a field: its value, nil where it is left out or null, an error where it is of another type. Let `emacs-as-harness--piece-field` be that function under a name that fits both, and use it for whole responses too. (**IO-120: OpenAI-style raw API interaction messages**, "A field of a response that may be left out may also be null"; **IO-122: OpenAI-style raw API response in pieces**, "Any field may be null, and then counts as left out".) So `"tool_calls":null` and content left out are no longer an unreadable answer.
   - Thinking and usage are read by one function each, shared by both readers. Thinking that is no string is none, in both.

3. A refusal that is a string comes after the content, in a whole response and in each piece; anything else counts as left out. (**IO-120** and **IO-122**, Each field: refusal.)

4. The text of an answer without one. In the one place where a whole message without a Tool request becomes an answer, before its Snapshot, content that is nil or blank becomes "(The model wrote no text.)". (**IO-120**, Each field: content.) From there it is any other answer: thinking, Snapshot, notice, transcript, fork, and the next request need nothing. A message with Tool requests keeps its content as it came.

5. The transcript's reader gives that content to an assistant message that has no content, no tool_calls, and no cut_off. The file is not touched. (**IO-121: Canonical transcript message encoding**, Each field: content.) A fork then writes the text into its own transcript.

6. An error. One function gives what a response has as `error`, at its top or in the first of its choices, null being none; `emacs-as-harness--error-message` reads the message from that, an object's `message` or the string itself. (**IO-123: OpenAI-style raw API error response**, Format; **IO-122**, Each field: error.)
   - A whole response with status 200 that has an error is no answer. The reason is the message, its first line, without the key, cut, as for an HTTP error: take that part out of `emacs-as-harness--http-error` and use it for both. Without a message it is 'unreadable answer'. (**UI-155: The reply where the model provider gives no answer**, cases 2 and 12; **BR-88: A provider's key goes to that provider alone**, Rule and Example 2.)
   - An HTTP error whose `error` is a string now says so after the status.
   - Until task 5, a message that came with an error in its choice is dropped, and the reason is told as in case 12. Task 5 keeps it.

7. The reader of pieces, by the HTML standard. (**IO-122**, Each field: event.)
   - A line ends in LF, CRLF, or CR. A CR ends it at once; where it is the last byte given, a LF at the start of the next bytes belongs to it. Bytes of length 0 change nothing.
   - A byte order mark before the first line goes, once.
   - The data of an event is gathered line by line, one space after the colon taken off, and read at the empty line, joined by line feeds. An empty line without data before it is nothing.
   - At the end of the response, the unended line and the event without its empty line are dropped, not read. So half an event at the end is `cut-off`, no longer `unreadable`, and a last [DONE] without an empty line does not count.

8. The reader of pieces, by what a piece may leave out. (**IO-122**, Format and Each field.)
   - No choices, choices null or empty, no delta, delta null: nothing to add, and the piece's usage and finish_reason are read all the same.
   - An empty id or name counts as left out.
   - A call-piece whose index is that of a call, with another id and a name, begins a call; later pieces with that index go on with the new one, and it stands after the old one. Look the index up from the last call back.
   - An error in a piece ends the response, also where a finish_reason stands beside it. The text of the same piece is read first.
   - A line, or the joined data of an event, over 16777216 bytes is out of its form: count as the parts are kept, before the line has ended, for a comment too. After the message is whole, that is no fault either. Hold the number in a variable, so that the test needs no 16 MiB.

9. An empty `finish_reason` counts as left out: some servers send one with each piece, and the first piece would then be the whole message. This step has its record once the record keeper has settled it in IO-122; cite it then. It is to be in before task 5 in any case. See `docs/knowledge-base/openai-style-streaming.org`, "An empty finish_reason".

10. `raw-api-start-shows-a-model-no-key-while-a-request-is-under-way` fails now and then, without a leak: a value described to a model is cut to its beginning, and where the request for the list of models still stands first, "(key key)" of the other falls outside. Let `start-test--call-while-held` call `start-test--wait-for-lists` before it calls its function: the server that holds the answer gives the list at once. The test stays as strict: what the request for the list holds is looked at, uncut, by `raw-api-start-writes-no-key-a-provider-repeats-with-its-timers`. (**BR-88**, Rule and Example 3.)

11. Write these tests, and no more, each seen failing first.
    - Changed, as the records changed:
      - `raw-api-request-joins-the-tool-calls-of-pieces`: the row with id, type, and name repeated has the same id; its second id was another one.
      - `raw-api-request-ends-a-message-in-pieces`: [DONE] without an empty line is cut off.
      - `raw-api-request-takes-no-piece-out-of-its-form`: half an event, no choices, and no delta leave the table; "data:" alone has its empty line.
      - `raw-api-request-reads-error-message`: an error that is a string is the message.
      - `views-show-each-line-of-a-content`: an answer of nil shows the text. That a name without a content has no empty overlay stays to be seen with an answer read from a transcript, whose content is an empty value.
    - Rows for the tables of the reader: list_files without arguments and then write_file, both with index 0 and an id of their own, then a piece with index 0 alone, which goes to write_file (today one list_files comes out, with write_file's arguments); empty id and name in a piece that goes on; the error as a string, in a choice, and beside a finish_reason; `"finish_reason":""` in each piece but the last; refusal after content, and one that is a number.
    - The response split at every length gets, besides what it has: a byte order mark, one event over two data lines, null for each field that may be left out, a piece without choices, one without delta. And the same response with CR alone, and with CRLF.
    - The bound, with the variable set small: a line of just that length and one byte more; an event of two lines, one byte over by the line feed between them; the same after a finish_reason.
    - A table of whole responses: tool_calls null; content left out; refusal; an error as an object, as a string, without a message, in the choice, and one with the key in it.
    - One Conversation: an answer with thinking alone, one with spaces and a line break, then a further message. The text is shown, in the transcript, and in the request; the notice says 'Answered'; in a Project with Git each has its Snapshot. A Tool request with content null keeps null.
    - An old transcript whose answer has no content, resumed: waiting, the text is shown and sent, the file is unchanged, a fork at it can be made.

12. The end-to-end tests see a real model.
    - Their patterns take `:content: .+` for an answer, and would now take "(The model wrote no text.)" too, where they failed before. In the four tests that look into the transcript, assert that the text is not that one.
    - Nothing else in them changes: the message they make by hand stays, and no real server can be made to send an error or a refusal.

13. Knowledge base.
    - `writing-tests.org`, "A test that fails now and then": the case of step 10. A test that looks for words in a value cut to its beginning fails when something else comes to stand first; *do* wait until what else is under way has ended, or look at each part by itself. 1570 tries, no leak.
    - `emacs-http-clients.org`, "How a model server sends a response in pieces": the times, measured again.

14. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## Known, and left

- Out of its form, and no source shows a server that sends it: content as an array of parts; `{"object":"error",...}` without an `error` field, which in pieces adds nothing; "[DONE]" with a blank after it.
- A [DONE] with nothing before it is a whole message without text, and so an answer that says so. **IO-122**, "The message is whole once a finish_reason or [DONE] has come".
- A finish_reason that says that the provider broke off, as "error" or "abort" without an `error` beside it, makes the message whole. The knowledge base lists them; no record tells them apart.
- A call-piece without an index begins a call where it has an id, also the id of the last call. **IO-122**, Each field: index. No source shows a server that repeats the id and leaves out the index.
- An old answer whose content is an empty value stays empty. **IO-121** names the one with no content alone.
