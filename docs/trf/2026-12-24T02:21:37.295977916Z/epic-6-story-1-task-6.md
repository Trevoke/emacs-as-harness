---
carried-out: 44b587b, c0ecc8e
---

QA.org and `site/index.html` say what the view does now, where they say something untrue. The pictures of the page and the lesson wait, to be made once.

It changes words only. It comes after epic-6-story-1-task-5.md and rests on 16f92e5, which has the user's own marks and notes.

## Steps

1. In QA.org, no mark and no word of the user changes: the ticks, the numbers after "How it feels", what follows "Feedback:", the boxes set in under an item, and the items under "Anything else". An item they ticked keeps its words and its tick; what looks different now goes under it, in a line that begins with "Now:" and has no box. Nothing is ticked for them. Check it at the end: every line `git diff` takes away is one named in steps 2 to 5.

2. "How to use this file".
   - The table: C-c C-c in a view is "send the message, or do the next step of a question". A new row: TAB, view, on ▸ or ▾, "open or close the Tool lines". (**UI-147: The view of one Conversation**, "TAB with point on that line opens and closes it"; **UI-152: The question before the running Emacs is changed**, "Each press of C-c C-c does one step".)
   - One bullet, so that it need not stand at each item below that names a Tool line: "Once an answer is there, the lines for what the model looked at or did fold into one, such as "▸ 3 Tools used". TAB on it opens them. A line that says something failed stays." (**UI-147**, case 8 and "Four kinds of line do not fold".)

3. A new section after "Found so far", so that what is new can be tried by itself: "New since your first round [0/6]", with UI-147, UI-152, UI-149, and SG-1 as its records, and "How it feels" and "Feedback:" as the others have. Its items:
   - "★ Ask something that takes a while → the line at the top of the view says "⠹ running 0:14", with a sign that moves and the time since you sent it; then "waiting"." (**UI-147**, case 5.)
   - "After an answer, that line ends in "18k of 524k": how much of the model's context is taken up." (**UI-147**, case 6.)
   - "You and the model are told apart: "You" and "Assistant", each with a bar and a colour. Can you tell them at a glance?" (**SG-1: Colours of the view of a Conversation**.)
   - "Ask about three files → once the answer is there, "▸ 3 Tools used". TAB on it opens and closes it; C-s for a file's name finds it inside." (**UI-147**, case 8.)
   - "★ Ask "Set fill-column to 100 everywhere", and press C-c C-c with point in the field → it goes to the question; press again → approved. The last line of the question and the top line say each time what the next press does." (**UI-152**, the steps and case 4.)
   - "While a question longer than the window is asked → "C-c C-c show the rest" until you have seen its end, and only then "load"." (**UI-152**, case 5; **UI-149: The question before an Extension of one file is loaded**.)

4. The items there are.
   - Not ticked, so their words change. In "Start and ask", the first: "its status "running", then "waiting"" becomes "the line at its top says "running", then "waiting"", and "assistant" becomes "Assistant".
   - Ticked, so each gets a "Now:" line: "Ask about one function" and "Ask about Emacs itself": "Now: these lines fold once the answer is there." "Write in the field": "Now: the line over it says "Message   C-c C-c send · RET new line"."
   - "Settings and keys". The first item has the question on two lines, "Change this Emacs?" and "fill-column in every Buffer without its own value: 70 → 100", and "C-c C-c until it is approved". The second, on the moment a question comes, becomes: "Press C-c C-c the moment a question comes → it goes to the question, and approves nothing." The third says that C-c C-k works from anywhere in the view. The fourth adds that point goes to the question, and that your text stays. (**UI-152**, its words and case 1.)
   - "Have something added to Emacs". The first item has "Load insert-date into this Emacs?" over "It can do anything Emacs can. It has [number] lines.", and in place of what it says of a long one: "C-c C-c goes to the question, shows the rest, and then loads; the last line says which." (**UI-149**, its words and case 2.)
   - "Ask for a picture": "approve it with C-c C-c" becomes "C-c C-c until it is loaded".
   - "Known, and left": the item on M-x becomes "M-x emacs-as-harness-views-send on a question goes through it but never approves, and does not say so." It has no mark, and stays one item, so the count stays. (**UI-152**, "M-x does not".)
   - The `:RECORDS:` lines: UC-99 becomes UC-100, UI-116 UI-152, UI-135 UI-149, and UI-141 UI-147, in both places. No other record named there is superseded.

5. Under the user's notes that this user story answers, one line each, set in, without a box, as "Found so far" has them: "State: built, for you to try: New since your first round." They are: "I can't see the "waiting" status"; the visual sign that a message has arrived; and all five under "Anything else". The notes on streaming and on "thinking" get theirs with step 7.

6. `site/index.html`, words outside the pictures only. The captures in it are what the harness showed: none is edited by hand.
   - "It does so only after the question has stood for a second and you have had its end in sight." becomes "The first press goes to the question, further ones show the rest of it, and only once you have had all of it in sight does a press load it." (**UI-152**, the steps.)
   - Where the page says that its pictures show the real harness: "They were taken before 27 December 2026, when the view of a Conversation got the looks it has now."
   - At the link to the lesson: "It shows the harness of 26 December 2026."
   - README.md and extensions-guide.md name neither the wait, the old question, nor the status: nothing to do.

7. Left for the end of the user story that brings streaming, as a task of its own, so that each is written once:
   - QA.org: "An answer comes whole, not word by word."; "I want this sooner: an answer that appears as it is written."; the State lines on streaming and "thinking"; what the six small changes add, as `"NAME", no such Tool`, "edit_file a.el, may have changed", the folded line that stands alone, and the two on keys.
   - `site/index.html`: "Answers come whole, not word by word."; the three pictures of a view, taken anew from the harness with a scripted server, as their captions say; and the sentence of step 6 on when they were taken, which then goes.
   - The lesson, `site-src/extend/` and `site/extend/index.html`, as below.

8. Read QA.org once in Org: the headings fold, the boxes can be ticked in a copy, and the counts are right. Open `site/index.html` once. No test covers these files, and no code changes.

## The lesson: run the trial again, once, after streaming

Until then it stays as it is, at 8e307eb, and the page that links to it says of when it is. What was weighed:

- Keeping it for good costs nothing now. But the note on "You, the gate" says that C-c C-c "waits until the question has stood for a moment", which is untrue, and the page may not be changed by hand. So it needs a build in any case, and then the check that comes with one.
- The trial costs little. `trial.el` runs at 6200f83 as it is; two ways took a second each, so all 240 take some minutes. In both the harness did what it did at 8e307eb, and only the question's words differ: its first line is two, and it has no line of keys.
- The build costs more: Visualize at its commit, a fresh agent that reads the 23 lines against their evidence, and a look at the picture at each step. Doing that once is right; now and again after streaming is not.

What it takes then:
- `trial.el`: `trial-again` no longer takes a last line off the question.
- `scene.mjs`: `question` shows the first two lines as the question, and finds "It redefines:" in the second. The pattern that takes the last line off goes.
- `evidence.mjs`: the revision, in two places, and the day; UI-149 of TRF-92 in place of UI-135 of TRF-87; and in the note on "You, the gate", that C-c C-c there goes to the question and shows all of it before it loads.
- `site-src/extend/README.txt`: the revision, the day, and TRF-92 among the records quoted.
- Then the trial, `texts.mjs`, the tests of the model, `evidence.mjs`, the read and the look, and the build, as that README says.
