---
carried-out: d22a1ac 32cf11c
---

One acceptance test, in test/use-cases/have-a-model-write-an-extension-of-one-file.el: the user asks for a command, reads it, approves it, uses it, starts Emacs again, and uses it still. Everything is real but the model, which is a local server with two answers. It takes about 4 seconds. No file of the package changes.

## What was looked at first

AGENTS.md, "How we test"; epic-12-by-use-case.md, "The use cases", agreed to by the record keeper on 2026-12-31; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/raw_api_server.py, which already gives a list of answers (`turns`); test/real-systems.el; Local Emacs test tool notes, "A trial in a terminal can be driven by a batch Emacs with term".

Emacs's own term.el is the terminal. So the user's Emacs is a real `emacs -nw`, its keys go through its command loop, and what the test reads is the screen. Nothing new is installed.

**What was tried**, on a copy of 5cf5432 on 2027-01-02: the whole test. With step 2 as it is below, it passed 15 of 15 runs: 3.9 seconds alone, 5.7 to 7.9 beside other work. Not tried: `elk acceptance`; a graphical frame; the limits of 120 seconds in step 2, as the trial had 30.

## Steps

One commit.

1. The file, and one test. It requires what test/integrations/separate-emacs.el does, and `term`. Its name does not end in `-test.el`. Its comments cite **UC-112: Have a model write an Extension of one file**, Main success scenario and Success guarantee, and the records below where each is checked.

2. The terminal, two or three small helpers: start Emacs, wait for words on the screen, press keys.
   - The user's Emacs has a throwaway HOME, with a .gitconfig that gives a name and an init file as the README gives it. The init file begins with a lexical-binding line, or a window with a warning opens. `XDG_CONFIG_HOME` is unset, and `LANG` is `C.UTF-8`.
   - The init file also sets `emacs-as-harness--try-seconds` to 120, so that a busy computer does not end the try.
   - *Do* call `term-char-mode` once the program is started, as `M-x term` does. In line mode, term takes what stands below the cursor for a line being typed, and loses part of the screen. Without the call 5 of 17 runs failed, each at the first prompt, which Emacs had written and term had lost. It depends on where the output happens to be cut.
   - *Do* set `locale-coding-system` to utf-8 in the terminal's Buffer, or the mark "●" shifts its columns.
   - `term-mode` and `term-exec` both run inside the stand-ins for the window's size that the notes name; 100 by 40 shows the whole question.
   - The screen is `term-height` lines from `term-home-marker`. What lies below them is an older screen.
   - Each wait is for a condition, with `acceptance-wait` and 120 seconds.

3. The story, in the order of UC-112's Main success scenario. The Project is a repository with notes.txt; the server's answers are a `load_extension` request for insert-date, and "Run it with M-x insert-date."

   | The user | Seen | Record |
   |---|---|---|
   | opens notes.txt, runs `emacs-as-harness-start-conversation`, and types the request | the question "Load insert-date into this Emacs?" | UC-112, Trigger and Main success scenario steps 1 to 3 |
   | reads | every line of the text is on the screen; no Extension is listed yet | **UI-149: The question before an Extension of one file is loaded**, its words; **BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule |
   | C-c C-c, which goes to the question | the status line says "C-c C-c load" | **UI-152: The question before the running Emacs is changed**, "it goes to the first line of the question" |
   | C-c C-c | "insert-date is loaded."; the model's answer; the second request to the server holds the same words | **UI-134: The reply once an Extension is loaded, or not**, its first paragraph; UC-112, Main success scenario step 4 |
   | goes to notes.txt, M-x insert-date, saves | the file on disk begins with a date | UC-112, Success guarantee |
   | leaves Emacs, starts it again, M-x insert-date, saves | the same, in a file written anew | **IO-98: Which Extensions are loaded when Emacs starts**; UC-112, Main success scenario step 5 and Success guarantee |

   - A key pressed before the question was drawn does nothing, as UI-152 says: "A key pressed before the last step was drawn is no further press". So the second C-c C-c is pressed again, once a second, while the status line still asks. One press was enough in every run.
   - The date is compared with a pattern, not with today's, so that midnight fails nothing.
   - The server and both Emacs are ended and the folder is deleted also where the test fails. An error shows the screen.

4. The breaks. Each was made in the trial, and each failed the test; the third and the fifth before `term-char-mode` was in it.

   | Break | Fails at |
   |---|---|
   | loaded without a question | the question |
   | the second C-c C-c does nothing | "insert-date is loaded." |
   | the model is not told | the second request |
   | the approved text is not kept | the second Emacs |
   | the Extension is not listed | the second Emacs |
   | listed Extensions are not loaded as Emacs starts | the second Emacs |

5. The words. Local Emacs test tool notes, "A trial in a terminal can be driven by a batch Emacs with term": what line mode does to the screen, and the coding. "The acceptance tests are run by =elk acceptance=": the new test and its seconds. Then `elk acceptance`, whole.

## What is lost

Nothing goes. `elk acceptance` asks for an endpoint and a model, which this test does not need; task 20 leaves that as it is.
