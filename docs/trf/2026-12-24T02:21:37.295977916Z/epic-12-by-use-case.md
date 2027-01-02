---
reviewed: false
---

# User story 4 of epic 12: each test has its place

AGENTS.md, "How we test", as the record keeper gave it on 2027-01-01. This story takes the place of what is left of stories 2 and 3 of epic-12.md. The everyday tests were run on c4db00c with the programs they start counted: 1063 tests, 241 seconds added up; 657 tests start nothing. Seconds of tests not yet written are guesses.

## 1. The use cases

A file of test/use-cases/ has the use case's name: `resume-a-conversation.el`. "Local" is test/raw_api_server.py, in place of the real model.

| Use case | Its test | What the user does | Model | Seconds |
|---|---|---|---|---|
| UC-90: Change a project in a Worktree | there: `acceptance-a-conversation-from-its-first-message-to-its-merge` | asks for a change | real | 16, later 10 |
| UC-36: Let a model run a project's commands | there, step 2 | has the Project's check run | real | |
| UC-110: Get the model's answer in a Conversation | there, steps 2, 3, 5 | waits, and sends a further message | real | |
| UC-97: Fork a conversation with its files | there, step 6 | forks at the first answer | | |
| UC-116: Merge a Worktree's changes into the project | there, step 7 | reviews, and merges | | |
| UC-94: Remove a Worktree | there, step 8 | removes the fork's Worktree | | |
| UC-109: Resume a conversation | to come; step 3 only empties a variable | quits Emacs, starts it, and goes on | local | 3 |
| UC-107: Inspect a project read-only | to come | asks what a file says | real | 4 |
| UC-112: Have a model write an Extension of one file | to come, agreed to on 2026-12-31 | asks for a command, approves it, uses it, starts Emacs again | local | 4 |
| UC-89: Have a model build an Extension | to come | the same, in the Project of their Extensions | local | 5 |
| UC-64: Let a model change the running Emacs | to come | sees the change, and approves | local | 1 |
| UC-104: Have a Conversation show a table or a chart | to come | asks for a chart, saves it, closes it | local | 1 |
| UC-108: Follow several Conversations at once | to come | opens one of two from the list, and sends a message | local | 2 |
| UC-111: Ask about a Buffer | to come | asks about a Buffer in no Project | local | 1 |
| UC-114: Install the harness | to come, after a trial | installs it from a clone and a local archive, and starts a Conversation | local | 10 |
| UC-10: Export a conversation | none: the package has no command for it yet | | | |

**Recommended: the one story stays one.** Of its six use cases each needs what the one before left: a fork an answer, a merge a change, a removal a fork. Split, each would make the repository, the Conversation, and the Worktree again. So 10 tests hold 15 use cases, in about 40 seconds.

What no user does leaves the story later, for the sets below: the script that tries to get out and the stopped command (step 4), the changed filter (4 and 5), the merge given up (7), the planted repository (9). The conflict (7) is an extension that `doubles-git-answers-as-git-does` holds.

## 2. The outside systems

"Everyday" are the tests that only the real thing can bear out, and so belong here. All others that start it go to its double.

| Set, test/integrations/ | In test/acceptance.el | Everyday | To be left |
|---|---|---|---|
| git.el | 4: `doubles-git-answers-as-git-does` and the three `emacs-as-harness-remove-…` | about 45 of 338 that start Git: a Worktree's start 9, which files are the Project's 14, Snapshots 4, forks 5, a repository made to fetch 1, the review 5, the merge 7 | 12 |
| bubblewrap.el | parts of the story | 22 of the 33 of commands: 14 of filters, 8 of what a command sees, reaches, and leaves running | 4 |
| separate-emacs.el, which tries an Extension | none | 18 of 38: 12 of what it redefines, 6 of what it can reach | 3 |
| emacs.el: ended, killed, unloaded, started anew | 9: the eight of epic-12.md, "The tests that quit, kill or unload", and `emacs-as-harness-merge-is-whole-where-emacs-is-killed` | 8 that start an Emacs: 5 in emacs-as-harness-test.el, 1 each in those of the views, the Worktrees, and raw-api-start | 10 |
| provider.el, HTTP and TLS | none | the 7 with the Python server | 2 |
| grep-and-find.el | none | about 9: 7 of `read_code`, 2 on pipes | 2 |

- Some 33 tests in about 60 seconds. The set of each system with a double has a comparison among them.
- **ETAF has no set.** It is a library in the same Emacs, as Org is. The 53 tests of the list take 2 seconds and stay. UC-108 and UC-114 use it for real.
- The merge where Emacs is killed follows no user, so it is no acceptance test any more. The four merges given up leave the everyday tests, where epic-12-story-3-task-10c.md had kept them.

## 3. How they are run

- `elk acceptance` runs test/use-cases/, and needs the endpoint and the model. `elk integrations` runs test/integrations/, and needs neither. Both need Git, bwrap, Python, and ETAF. Each has one Emacs and one throwaway home, by the functions there are now.
- `elk test` takes each `-test.el` in test/ and every folder below it, `elk test-4x` those in test/ alone. **So no file of the two folders ends in `-test.el`.**
- A builder runs `elk integrations` after a change to what is passed to an outside system or to a double's answers, and `elk acceptance` after one to what a user does. The foreman runs both as epic-12.md says.

## 4. The tasks

Each leaves all tests passing. The test on the real thing is there before an everyday one goes.

| Task | Size | Replaces |
|---|---|---|
| 17. Two folders, two tasks of elk, the 14 tests moved unchanged: epic-12-story-4-task-17.md | S | |
| 18. The double for programs, and 20 tests of a try on it | M | 11, steps 1 to 4 |
| 19. separate-emacs.el; its 18 everyday tests go | M | 11, steps 5 to 7; 7 |
| 20. UC-112, with a local server that gives a list of answers | S | 7 |
| 21. Commands: 10 tests on the double; bubblewrap.el, with what is in steps 4 and 9 | M | 12 |
| 22. Filters in bubblewrap.el, with the changed filter | M | 12 |
| 23. provider.el | S | 8 |
| 24. A Worktree's start and Snapshots: git.el, and the double | M | 13 |
| 25. Forks, the same way | M | 13 |
| 26. The review and the merge, with the merge given up | S | |
| 27. Which files are the Project's; grep-and-find.el | M | 14 |
| 28. emacs.el: the 8 come, and those that start the same Emacs become one | S | 14 |
| 29. UC-109 and UC-107 | S | |
| 30. UC-64, UC-104, UC-108, UC-111, a commit each | M | |
| 31. UC-89 | S | |
| 32. UC-114, after a trial | M | |
| 33. What another test checks already, shown to the record keeper first | S | 16 |

Task 15 is carried out. Tasks 18 to 22 hold 108 of the 241 seconds.

## 5. What changes in epic-12-story-3-task-11.md

Its double, measures, texts, and breaks hold.

- Step 5: the 18 tests of what an Extension redefines and can reach become two in separate-emacs.el, one for each text. Its last line, insert-date asked about and loaded, becomes the test of UC-112.
- Step 6, the comparison with the double, goes to separate-emacs.el, and runs with `elk integrations`.
- Questions 1 and 2 are answered by the rule: yes. Question 3: the 14 filter tests belong in bubblewrap.el, as one or two. Which of their claims are let go is asked in task 22, with the list.

## Settled by the record keeper on 2027-01-01

- The story of UC-90, UC-36, UC-110, UC-97, UC-116, and UC-94 stays one acceptance test.
- UC-10: Export a conversation stays as it is. It is not reified yet, and that is fine for now; its acceptance test comes with it.

## Seen on the way

- For task 23, provider.el: `raw-api-request-asks-nothing-about-insecure-connection` and `raw-api-request-leaves-slow-connection-alone` failed once on 2027-01-02, "cannot reach https://localhost:…", with `elk integrations` beside `elk test-4x`; they passed in the two runs after. Why is not known; load is a guess.
- The record keeper on those two, 2027-01-02: ignore the model's server, we do not control it; "be conservative in what you send out and be liberal in what you accept". So nobody looks for why they failed. Task 23 keeps to that: tests of what we send are exact; tests of what comes back show that we take what servers differ in, and none holds a server to one behaviour. Where the two fail again, they are made simpler or listed to go.
- Settled by the foreman on 2027-01-02, by the rule of AGENTS.md: the two tests of named pipes stay in the everyday tests until task 27; that Emacs runs no filter as a file is visited goes to bubblewrap.el, with step 9 of the story; `elk acceptance` asks for an endpoint and a model as now, to be looked at again with task 31.
- From the review of d22a1ac: that an Extension is tried in a separate Emacs (UC-112, Main success scenario, step 2) is held by separate-emacs.el, and not by the acceptance test, which would pass without it. What the acceptance tests of a user at a real Emacs share stands in test/real-systems.el.

## Stopped on 2027-01-02

Tasks 22 to 33 are not carried out. The record keeper did not ask for every old test to be rewritten. Task 21 and the mends of task 20, both under way, are the last. New tests follow AGENTS.md, "How we test"; an old test moves only where the part of the harness it covers is changed anyway.
