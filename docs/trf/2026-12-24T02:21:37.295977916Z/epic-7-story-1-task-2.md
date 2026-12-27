---
carried-out: f73de68, 923abde
---

Four small changes, and tests for what already stands. It comes after epic-7-story-1-task-1.md, and rests on `docs/knowledge-base/emacs-text-views.org`, heading "Folded lines in a view", and on `docs/knowledge-base/writing-tests.org`, headings "Seeing a test fail" and "Fewer tests, by less code".

Steps 1 to 7 were tried on a copy of ce5b1a4, with the citations moved: about 20 lines. The tests of the view and of Conversations with a server then failed only where step 8 names them, and so did those of Worktrees that have to do with edits. The others were not run.

## Steps

1. Lines fold only where two or more of them would be hidden. One that could fold beside lines that do not stays as it is. `emacs-as-harness-views--folds-p` then asks one thing of one number: put it where it is used, and take the function out. (**UI-153: The view of one Conversation**, "where two or more of the lines of Tool requests could fold; where only one could, it stays as it is", and case 8.)

2. In `emacs-as-harness--shown-messages`, what follows reads the reason of the refusal from the Tool message that answers the request. Read that message once, and use it for the command's line too.

3. Where the reason is "operation not declared" and `emacs-as-harness--tools` has no such operation, the line is '"[operation]", no such Tool', and nothing else of the request. (**UI-153**, case 12; **IO-106: Tool interaction messages**, Each field: reason.)
   - The operation is written by `emacs-as-harness--print-value`, whose quotes stay on here: a model can put anything into a name.
   - A Tool the harness has and the user has not enabled keeps the line it has now.

4. In `emacs-as-harness--edit-outcome`, both messages that now give no words, of a request interrupted and of one without a result in time, give ', may have changed'. (**UI-153**, case 13.)

5. Where the reason is "the user did not approve this change", the operation is set_variable or bind_key, and the Conversation has no change for the request, the line has ', refused' after it. (**UI-153**, case 14.)
   - load_extension does this already. The two are named, since a Tool of an Extension gets the same reason though the user was never asked.
   - Where the user was asked since Emacs was started, the change has its own line, as now. (**UI-153**, case 3.)

6. Each line of steps 3 to 5 is given as `(:not-done LINE)`, so that it does not fold. The docstring of `emacs-as-harness-conversation` says so. (**IO-117: What an Extension can do with a Conversation**, Each field: not-done.)

7. `emacs-as-harness--ask-context-length` keeps what a response gave only where it is a body, which a 2xx response alone gives. With any other status the entry goes, as where no response came, and a later message asks again. (**IO-118: OpenAI-style raw API list of models**, the paragraph on the writer.)

8. The tests that change, each seen failing first with its new expectation:
   - `views-fold-the-lines-between-messages-once-the-answer-is-there`: a change with one line beside it has no fold. `views-show-each-message-and-the-question-as-a-block`: the same.
   - `raw-api-context-length-comes-only-from-a-good-list`: two requests for 401, 500, and the redirect. (**IO-118**.)
   - `emacs-as-harness-view-shows-each-edit`, in `test/emacs-as-harness-worktree-test.el`, the edit that was interrupted and the one out of time: `(:not-done "edit_file a.el, may have changed")`. (**UI-153**, case 13.)

9. Write these tests, and no more:
   - A table of shown lines: an operation no Tool has, with a quote and a line break in its name; the same with an answer not there yet; one the harness has and that is not enabled; write_file interrupted; set_variable and bind_key refused, without a change; the same reason for another Tool's operation, which gets no word. (**UI-153**, cases 12 to 14.)
   - Through the harness: the user refuses a change, and the line is read after a fork and after a resume. (**UI-153**, case 14.)

10. What stands already, by the citations task 1 moved:
    - The Buffer in which Emacs keeps what a process received, also by an indirect Buffer: `emacs-as-harness-no-tool-reads-what-emacs-decoded-last` covers it. Cite **BR-89**, **BR-90**, and **IO-119**, Each field: buffer and content, over it and over the function that refuses. (**BR-89: read_buffer reads Emacs buffers and refuses undeclared operations**, Rule; **BR-90: describe_symbol describes commands, functions and variables and refuses undeclared operations**, Rule; **IO-119: Arguments and results of the inspection Tools**.)
    - 4 MiB of the list of models: `raw-api-a-list-is-read-no-further-than-its-bound` covers the bound, with a smaller number. Add to it that the number is 4194304 by default. (**IO-118**, the paragraph on the writer.)
    - A key in the model's answer stays as it came: no test says so. Write one: the answer "Your key is sk-made-up." is the same in the view, in the transcript, and in the next request. It passes at once; see it fail with the key taken out of answers. (**BR-88: A provider's key goes to that provider alone**, Example 5.)

11. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Known, and left

- A response to the list of models with another status than 2xx and more than 4 MiB counts as a good one without the number. It is not asked again.

## Known and left, from the review

- An edit that had not begun when the user stopped the Conversation says ', may have changed' too: IO-106 gives an interrupted call the same words whether or not it had begun, and UI-153, case 13, goes by them.
- ', refused' can stand where the user was not asked: where an Extension declares set_variable or bind_key anew, or in a transcript made by hand. A fork's transcript has no Approvals to tell the two apart by.
