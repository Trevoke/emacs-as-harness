---
carried-out: false
---

The tests follow `docs/knowledge-base/writing-tests.org`.

1. Let `emacs-as-harness-stop-conversation` take a session_id, which may be left out. Given one, it stops that Conversation where it is running or asking, by `emacs-as-harness--stop` as now, and returns t; where it is neither, or not open, it returns nil, changes nothing, and says nothing. The tests assert, with two Conversations running, that the one named is stopped and the other goes on; that its request is dropped and the user reads "Stopped: …"; and nil for one that waits and for a session_id nobody has. (**IO-59: What an Extension can do with a Conversation**, Format, stop, and the paragraph after the fields; **UI-63: The reply once a Conversation is stopped**, its words; **UC-59: Get the model's answer in a Conversation**, Extension 1b; **DD-20: Conversation status**, running and asking.)

2. Called without one, it is the user's command. In a Buffer whose `emacs-as-harness-view-session-id` names a Conversation, it stops that one, and asks nothing however many run; where that one is not running, it stops none and says "This Conversation is not running." In any other Buffer it does as now. The tests assert, from a view, the one stopped while two run, and the reply where the view's waits and another runs, which goes on. (**UI-66: The command that stops a Conversation**, its words; **UI-63: The reply once a Conversation is stopped**, case 2.)

3. Bind C-c C-k to the command in `emacs-as-harness-views-mode-map`. A test presses it in the field, with a draft there and an answer awaited: the Conversation waits, the view says so, and the draft stays. The test of what the views use of the core gets the command. (**UI-66: The command that stops a Conversation**, "C-c C-k runs it in the view"; **UI-72: The view of one Conversation**, "keeps its text otherwise"; **ADR-16: Build the harness's own features as Extensions**, Decision.)

4. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Stop one Conversation in a terminal, in an `emacs -Q -nw` with a HOME of its own and a mock provider that answers late: the answer never shows, and a further message goes. (**UC-59: Get the model's answer in a Conversation**, Extension 1b.)
