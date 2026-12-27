---
carried-out: ab3098b
---

A function that reads a response in pieces, by itself: it has no network, and nothing calls it until task 5. It comes after epic-7-story-2-task-3.md, and rests on `docs/knowledge-base/emacs-http-clients.org`, headings "How a model server sends a response in pieces", "Where a key shows that a response repeats" and "How long a large response takes", and on `docs/knowledge-base/writing-tests.org`, headings "A table of faults" and "Seeing a test fail".

One of some 50 lines was written and measured, apart from the harness:

| What it was given                         | not compiled | compiled |
|-------------------------------------------|--------------|----------|
| 20,000 pieces, one at a time              | 0.40 s       | 0.18 s   |
| the same, 64 KiB at a time                | 0.33 s       | 0.17 s   |
| the same, 16 bytes at a time              | 0.79 s       | 0.38 s   |
| one line of 16 MiB, 4 KiB at a time       | 0.21 s       | 0.21 s   |
| 64 MiB without a line break, 64 KiB at a time | 0.11 s   | 0.06 s   |

A response of 298 bytes, with letters of two to four bytes, CRLF, a comment, and "data:" without a space, gave the same split at every length from 1 to 298 bytes.

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `json-parse-string` reads each event; a Buffer with `json-parse-buffer` would leave what came in a Buffer.
- `emacs-as-harness--response-reader` takes the frame of a response off: the header, the chunks. It hands the body on only at its end. That it hands on parts as they come is for task 5; this reader is given the body's bytes, without the chunks' sizes.

## What it is given, and gives

The maker of a reader gives a reader; each reader reads one response.

- Given bytes, a unibyte string of any length, it gives nil while more is to come, or how the message ended:
  - `whole`: a finish_reason had come, and then [DONE], or the end of the response, or a fault;
  - `cut-off`: the response ended before that;
  - `unreadable`: an event was out of its form before that;
  - `(error . TEXT)`: the provider sent an error before that, with TEXT the JSON it sent.
- Given nil, the response has ended: it gives the same, and never nil.
- Asked for the message, it gives what has come so far, in the form `emacs-as-harness--response-content` gives: the text or nil, the calls or nil, the total tokens or nil, the thinking or nil. It can also be asked whether the message is whole, while it waits for the usage.
- Once it has ended, more bytes change nothing.

## Steps

1. Lines. Look for the line feed in the new bytes only, and keep what is left of a line as a list of its parts, joined once its end is there: joining at each read takes time that grows with the square of the line. A carriage return at the end of a line goes. (**IO-113: OpenAI-style raw API response in pieces**, Format and Each field: event.)

2. A line that begins with "data:" is an event, read as its line ends, without waiting for the empty line. One space after the colon is taken off, where there is one. Every other line is passed over: a comment, an empty one, "event:", "id:". (**IO-113**, Each field: comment, "A field, or a line, that is not named here is passed over".) At the end of the response, a line without an end is read as well: what is left of a cut event is no JSON.

3. Decode a whole line at a time, so that no letter is split. Bytes that are no UTF-8 make the event unreadable, as they do a whole response now. (**IO-113**, Format, "JSON (RFC 8259)".)

4. The event is [DONE], or an object. (**IO-113**, Format.)
   - With `error`, other than null, the response ends with it. (**IO-113**, Each field: error; **IO-49: OpenAI-style raw API error response**.)
   - Otherwise `choices` must be an array. An empty one is passed over, but for the usage. Of others the first is read.
   - `delta` must be an object. In it, content and thinking are a string, null, or left out; an empty string adds nothing. Of the two names of thinking, `reasoning_content` counts in a piece where it has text. (**IO-114: OpenAI-style raw API interaction messages**, Each field: reasoning_content.)
   - `finish_reason`, a string, makes the message whole, after the delta of the same piece is read.
   - `usage` is read by `emacs-as-harness--tokens`, from any piece that has a number; the last one counts. Null, or anything else in it, is not known. (**IO-114**, Each field: usage.)

5. Tool calls. (**IO-113**, Each field: index, id, type, name, and arguments.)
   - A call-piece with an `index` goes to the call with that index, or begins it. Without one, a call-piece with an `id` begins a call after all others, and one without goes on with the last; out of its form where there is none.
   - The first id, type, and name of a call count: some servers repeat them with each piece. Only the arguments are joined, and are "" where none came.
   - The calls stand in the order of their index. Each is a hash table as `json-parse-string` gives, so that all that reads a call now can read it, with type "function" where none came.
   - As the message becomes whole, each call has to pass `emacs-as-harness--tool-call-p`; where one has no id or no name, the response is `unreadable`, and not whole. That the arguments are JSON is not looked at here: a Tool's request is checked as it is now.

6. Once the message is whole, only the usage is taken: no further text, no further call. An error, an event out of its form, or the end then gives `whole`. (**IO-113**, "The message is whole once a finish_reason or [DONE] has come"; **BR-87: A model's message counts only once it is whole**, Rule.)

7. Any error signaled in reading an event is caught there, and gives `unreadable`, so that no text of the response is in an error's words. Catch no quit. (**BR-88: A provider's key goes to that provider alone**, Rule.)

8. The reader is given as an uninterned symbol, whose function it is, as the request does with the reader it has now. A function closed over by a process or a timer is written with all it holds: tried with a made-up key in a text and in half an error, the function wrote the key, and the symbol did not. (**BR-88**, Rule and Example 3.) The TEXT of an error may hold the key. Say in the docstring that whoever takes it holds it in the same way, and takes the key out before anyone is told.

9. No bound on a line, or on a response, for now: no record has one, and it would decide when a message is cut off. What there is until then: the user sees the time go on, and stops it; a long line costs memory, and little time. Where the record keeper gives **IO-113** a number, the line that passes it is out of its form, and the count is made as the parts are kept.

10. Write these tests, and no more, each seen failing first:
    - One response with all of it, from the form the real server sends, split at every length from one byte to the whole: letters of two to four bytes, CRLF and LF, "data:" with and without a space, comments, "event:", unknown fields, thinking, text, null usage, usage in an empty choices, [DONE]. The same each time.
    - A table of Tool calls: two by index, interleaved, the second first; id and name repeated; without index, two calls; a call without arguments; one without an id; one without a name; one that goes on where none began.
    - A table of ends: [DONE] alone; a finish_reason and then the end, an error, no JSON, more text; the end before either; an error before either, and `"error":null`, which is none; [DONE] without a line end. For each, what it gives and the message.
    - A table of events out of their form, each after a piece with text, which is kept: half an event, an array, a number, no choices, no delta, a number as content, arguments that are an object, bytes that are no UTF-8, "data:" alone.
    - The key: a reader that was given a made-up key in a text, in an unfinished line, and in an error, closed over by a function, which is written with `print-circle`: the key is not there. (**BR-88**, Rule.)
    - No test for time.

11. Add to `docs/knowledge-base/emacs-http-clients.org`, under "How a model server sends a response in pieces", the times above, and that `json-parse-string` signals an error for half of a surrogate pair, as "\ud83d" alone.

12. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## Known, and left

- A message that is whole with neither text nor a call is given as that, with text nil. What becomes of it is the question named in epic-7-story-2-task-3.md.
- A field named here that is null, where the form has no null, is out of its form: `"tool_calls":null` in a delta cuts the message off. A whole response with it is an unreadable answer now. A question to the user is out.
- A server that splits an escaped surrogate pair over two pieces has its message cut off.
- A server that gives two calls the same index has them joined into one, whose arguments are no JSON; the Tool then gives an error.
- A finish_reason "length" makes a message whole that the model did not finish, as in a whole response now.
