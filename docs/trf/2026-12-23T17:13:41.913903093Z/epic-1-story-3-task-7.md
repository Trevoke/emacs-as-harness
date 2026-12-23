---
carried-out: false
---

1. Add the defcustom `emacs-as-harness-requests-per-message`, a whole number of at least 1, by default 50. (**DD-21: Request limit defcustom**.)

2. Count in a Conversation's run the requests `emacs-as-harness--agent-loop` sends, so that the next message from the user, which gets a run of its own, counts from the start. Before each request but the first, once the Tools of the response before it are carried out and what they gave is added, compare the count with the defcustom: where it is reached, send nothing more, and end as where no answer comes, with the status failed, the reason "no answer after [requests] requests", the number being that of the requests sent, and the failed event, told once. With a limit of 2, the tests have a model that answers in its second response, whose answer the user gets; and one that requests two Tools in each response: both requests of the second and their results are in the transcript, no third request is sent, and the notice is "No answer: [first message] (no answer after 2 requests)". (**BR-53: A model that keeps requesting Tools is stopped**, Rule and Examples 1 and 2; **UC-52: Get the model's answer in a Conversation**, Extension 3c; **UI-52: The reply where the model provider gives no answer**, case 9; **UI-45: The notice that a Conversation has its answer, or gets none**, case 1; **DD-20: Conversation status**, failed.)

3. Test that at the limit too, a Conversation the user stops while its last Tool works, and one whose last result cannot be written, end as they do before it, with no failed event. No new code is expected, since the comparison comes only where `emacs-as-harness--add` returns non-nil. (**UC-52: Get the model's answer in a Conversation**, Extensions 1b and 3b.)
