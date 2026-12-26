---
carried-out: c7fc900
---

What the review of 68d6090 found. The Extensions' way is given to the user once steps 1 and 2 are in. The reviewer's trials: `rev-e5s7b/lab` under the scratchpad. Line numbers are of emacs-as-harness-tools.el at 68d6090. Each step begins with its row in a table of tests there is, or a test, seen to fail.

1. No key typed before the question is shown answers it: `discard-input` once the text is on the screen and before `yes-or-no-p` (2842-2858). (**UL-13: Approval**; **BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
2. At a start, a library found under the Extensions' Project is never taken by the ordinary `load`: neither an .elc where [name].el is missing, nor an Extension that is not listed; each is held to its approved text (2511-2524). (**BR-31**, Rule; **IO-98: Which Extensions are loaded when Emacs starts**, Each field: line.) Rows: the .elc alone, required by an approved one, with its directory on load-path; one not listed, approved, and not approved.
3. After the yes, the command looks again at the version before; where it is another one, it shows the question again, as `emacs-as-harness-answer-change` does (2895-2900). (**BR-28**, Example 3.)
4. A library found in the Extension's own directory does not make its name a library's (1760-1763). (**IO-105: Arguments and results of the Tools that change Emacs**, Each field: error.)
5. C-g while the approved text loads leaves UI-134's reply to be read, not "Quit" (2897). (**UI-134: The reply once an Extension is loaded, or not**, case 2.)
6. While it asks, the minibuffer's own keys scroll the text shown (`minibuffer-scroll-window` or its like), and the Buffer is gone afterwards, its window closed or not (2846-2855). (**UC-98: Have a model write an Extension of one file**, Stakeholders and interests, i1.)
7. A start compares the sizes of the two files before it reads them (2500). (**IO-98**, Each field: line.)
8. Tests for the guards none holds: a yes to the command with no name in Git (1857); an edit saved while the text loads (2656); the empty answer says nothing (2871). `emacs-as-harness-start-loads-one-another-requires-before-it` is not to depend on the locale's quotes.

## Known, and left

- An edit the user approved, but which Git could not commit, is replaced by the next version they approve; the question shows its lines as taken out. (**BR-17: User source state changes only by a change the user approved** holds.)
- Where ~/.emacs.d is itself a Project and Worktrees are kept outside it, a merge there can write the approved texts, as it can the init file.
- An approved Extension that loads another file of the Extensions' Project by its path is refused at a start, and the reply names that file as if it were an Extension. An Extension is one file, as **IO-97: Where the user's Extensions are kept** has it.
- C-g between the yes and the load ends the command with nothing said, and nothing loaded.
