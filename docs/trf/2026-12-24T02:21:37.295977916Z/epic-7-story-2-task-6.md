---
carried-out: 574c4dc
---

A stop and a quit keep what came of the message. It comes after epic-7-story-2-task-5.md, and rests on `docs/knowledge-base/emacs-windows-and-messages.org`, heading "What is asked as Emacs is quit", on `docs/knowledge-base/confined-commands.org`, what it says of `kill-emacs-hook` and signals, and on `docs/knowledge-base/writing-tests.org`, headings "Waiting", "A process started under another HOME" and "What a HOME of the test's own moves".

It was tried on a copy of 980287c with my own trial of task 5 in it, without the finish_reasons of TRF-97: some 40 lines. The tests of Conversations, the view, and forks passed there, with the code of task 7 in it too, but for eight: the three that step 7 names, and five whose stand-ins for the reader of a response take no argument, which failed with task 5 alone as well. Not tried: a stop after "length", and the two functions on `kill-emacs-hook` in either order with a real Snapshot; a stand-in for the Snapshot was used. What a stop did:

| When the user stops | What stands after it | The transcript |
|---|---|---|
| nothing has come | nothing | nothing |
| only thinking | the thinking, "Cut off here." | the thinking, cut off |
| text | the text, "Cut off here." | the text, cut off |
| half a Tool request, no text | "Cut off here." | a message cut off, with neither |
| text and a whole Tool request, waiting for the usage | the text, "Cut off here."; no Tool called | the text, cut off |
| a whole answer, waiting for the usage | the answer | the answer, without a Snapshot |

After each a further message was sent at once, and answered. A stop took 1 ms, and some 50 ms with a write in batch Emacs, which waits for the disk.

What a quit did, in an Emacs of its own, with Conversations whose model was writing:

| How Emacs ended | Kept | It took |
|---|---|---|
| `kill-emacs`, 3 Conversations | 3 | 27 ms |
| the same, one transcript not to be written | the 2 others | 34 ms |
| the same, with a function on the event hook that asks | all; nothing was asked | 53 ms |
| `kill-emacs`, 10 Conversations of 2 MB each | 10 | 255 ms |
| SIGTERM, SIGHUP, SIGINT | all | 24 to 33 ms |
| SIGKILL | none | |

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `kill-emacs-hook` runs once Emacs is going to end: after the questions of `kill-emacs-query-functions`, and with `kill-emacs` called by itself or by the three signals. A no to a question comes before it, so nothing has to be taken back.
- `emacs-as-harness--change-transcript` puts a new file in the place of the old one in one step, so an Emacs killed in the middle leaves a transcript that is whole.

## Where it rests on task 5

- That the reader of pieces can be asked at any time what has come, and how it is settled: whole, out of tokens, or not yet.
- That one place makes the message that was cut off. This task asks it from there, and makes none of its own.
- Where either came out otherwise, change steps 1 and 2, not the rest.

## Steps

1. The function that `emacs-as-harness--raw-api-request` returns to end the request can also be asked what has come: nil where nothing has, or one message. (**BR-87: A model's message counts only once it is whole**, Rule.)
   - Whole, and without a Tool request: an answer, with "(The model wrote no text.)" where it has no text. The model has written it to its end; only the usage is still to come.
   - Anything else: the message as task 5 makes it for one that was cut off, without its Tool requests. Whole with a Tool request is among these, since the user stops it before any is carried out; and so is one that ran out of tokens. (**UC-101: Get the model's answer in a Conversation**, Extension 1e, "carries out no Tool request of that message".)
   - A response that comes whole, and not in pieces, counts as nothing come until it has ended.

2. The Conversation has a place for that function, from when the request is made. It is emptied wherever the message ends: as it is added, as the Conversation fails, as the harness itself fails, as the user stops it, and as a new run begins. While the Snapshot of an answer is made, it gives that answer. Task 7 shows what it gives; that it is never left behind is what to look at in the review.

3. What `emacs-as-harness--stop` calls to drop the request, asks first, then ends the request, and then adds the message by `emacs-as-harness--add`, only where the status is `waiting`, as it is after a stop. It is the way a Tool's drop adds what the Tool gave. An error of the harness's own goes through the same drop with the status `failed`, and keeps nothing, as now. (**UC-101**, Extensions 1b, 1e, and 3d.)
   - Ask before ending, and end before writing, so that nothing that comes later is used.
   - The order stays: what is told of is in the transcript first. (**IO-116: The events an Extension can follow**, the paragraph on the writer.)
   - A message that was cut off: 'Stopped: [first message]', and the event `stopped`, as now. No reply stands in the view: "Cut off here." does. (**UI-139: The reply once a Conversation is stopped**; **UI-153: The view of one Conversation**, case 11.)
   - An answer: it is told as `answered`, and neither 'Stopped' nor `stopped` follows, as with a stop while the Snapshot is made. It has no Snapshot, and no fork can be made at it. (**UC-101**, Extension 4a.)
   - Not to be written: the Conversation waits, what came stays in the view, and the reply says that the transcript lacks it. (**UC-101**, Extensions 3b and 4b.)
   - With a question open, with a Tool running, or while the user is asked about the provider, nothing changes: no message is under way.

4. A quit: one function on `kill-emacs-hook`, for each Conversation in turn.
   - Where the Snapshot of an answer is being made, end that, and write the answer without one, as a stop does. Today that answer is lost.
   - Where a message is under way, do what step 3 does, without a word and without an event. A Tool's operation is left alone: what a stopped Tool gives is for a stop.
   - It asks nothing, and nothing it calls can: with `inhibit-interaction`. It tells no function on `emacs-as-harness-event-functions`, since such a function could ask, or take long. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)
   - It signals nothing: each Conversation by itself, an error or a quit caught, so that one transcript that cannot be written costs no other, and the rest of the hook runs.
   - Never on `kill-emacs-query-functions`: with a no there, the Conversations go on writing.
   - `emacs-as-harness-unload-function` takes it off the hook.
   - The Snapshot has a function of its own on this hook. In either order the answer must be written, once, and no process left; try it with a real Snapshot.

5. Nothing for what is sent afterwards: a message that was cut off is sent with its text, or not at all without text, and the user's next message after it. An answer kept by a stop is sent as any other. (**IO-124: OpenAI-style raw API interaction messages**, "An assistant message that was cut off"; **BR-87**, Examples 2 and 3.)

6. Nothing for a resume: a message cut off by a quit is the last of its transcript, and the Conversation stands as failed, without a reason. (**UC-95: Resume a conversation**, Extension 2b; **UI-156: The reply where the model provider gives no answer**, "since its transcript keeps no reason".)

7. Write these tests, and no more, each seen failing first. Every Emacs has a throwaway HOME, and each test binds `emacs-as-harness-worktree-root`.
   - The table of stops above, with "length" after a text as one more row, and the server that holds the connection. Task 5's test of a stop becomes this one. For each: the status, what is shown, the events, the echo area, the drawer, no request and no timer left; and then a further message at once, with the messages of its request.
   - A stop where the transcript cannot be written: the reply, and that the next message writes both.
   - An error of the harness's own while text comes: nothing of it is kept.
   - A quit, in an Emacs of its own that ends by `kill-emacs`: three Conversations whose model writes, the first with a transcript that cannot be written, and a function on the event hook that asks. The two others have what came, resumed they stand as failed, and Emacs ended. The same Emacs once more, ended by SIGTERM.
   - The function of the quit called by itself: while a Snapshot is made, the answer is written, once, also where it is called twice; with a Tool running, the transcript is unchanged.
   - Three tests put a function without arguments in place of the one that ends a request: `raw-api-start-uses-nothing-that-arrives-once-stopped`, `raw-api-start-stops-the-request-that-follows-a-tool`, and `raw-api-send-uses-nothing-of-an-earlier-request`. Let theirs take any, and give nil when asked.
   - No test for time, and none for SIGKILL.

8. Knowledge base, `emacs-windows-and-messages.org`, "What is asked as Emacs is quit": the second table above. `writing-tests.org`: a `defvar` in a test, of a name the harness binds by `let`, makes that a dynamic variable for the harness too, where it is not compiled; a `defvar` of `ended` kept every request from ending. *Do* give a test's variables names that begin with the test's.

9. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## What differs for the user

- After C-c C-k what the model wrote stays, with "Cut off here.", and the model is sent it with the next message.
- After a quit it is there when the Conversation is resumed.

## Known, and left

- An Emacs that crashes, is killed by SIGKILL, or loses its power keeps nothing of a message half there. The transcript has nothing of it before it ends: **BR-87**, Rule, "writes nothing of it to the transcript".
- A quit while a Tool runs leaves its request without a result, as now; a resume adds an error for it. **UC-101**, Extension 1d.
- A SIGTERM in the middle of the transcript's write loses that message: the transcript stays whole, a temporary file `ses_….org.XXXXXX` stays beside it, and the Snapshot's ref stays. It is not mended, since writing again at the quit could write the message twice.
