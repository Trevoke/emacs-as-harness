---
carried-out: false
---

It is carried out only if the record keeper wants it now. The tests follow `docs/knowledge-base/writing-tests.org`.

1. Note while `emacs-as-harness--answer` makes a change that one is being made, also where it is left by an error, C-g, or a throw. (**BR-29: The running Emacs is changed by one Conversation at a time**, Rule.)

2. Where the user approves another meanwhile, `emacs-as-harness-answer-change` takes the answer and keeps it at the end of a list, and gives t. The question is no longer asked, and the Conversation goes on as running. A refusal waits for nothing. (**BR-29: The running Emacs is changed by one Conversation at a time**, Example 2; **IO-72: What an Extension can do with a Conversation**, answer.)

3. Once no change is being made, make those kept in their order, each from `emacs-as-harness--later`. One whose Conversation was stopped is dropped. Where what is there is no longer what the user was shown, nothing is changed, and the question is asked again. (**BR-29: The running Emacs is changed by one Conversation at a time**, Rule; **BR-28: An Approval covers one exact change**, Example 3; **UC-75: Get the model's answer in a Conversation**, Extension 1b.)

4. Write one test, and no more: an option whose own function waits in a recursive edit, in which two more changes are approved, to the same variable, and one is refused. The first is made, then the second; the third is asked about again; the refusal came at once. (**BR-29: The running Emacs is changed by one Conversation at a time**, Example 2; **BR-28: An Approval covers one exact change**, Example 3.)

5. Cite the records over what reifies them, and run `elk test` and `elk test-4x`. (**BR-29: The running Emacs is changed by one Conversation at a time**.)
