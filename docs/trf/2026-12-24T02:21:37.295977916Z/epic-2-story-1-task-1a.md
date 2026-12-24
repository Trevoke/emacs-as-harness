---
carried-out: f85829477169f5644eaab25722c9648e8d4b3391
---

This task comes before task 2. It rests on a reading of the code at d94aefa: 257 lines cite a record that TRF-45 superseded, all of them comments, in emacs-as-harness.el, emacs-as-harness-tools.el, and the four .el files in test/. It changes no behaviour, so it adds no test.

1. Run `elk test` and keep its count, to compare with in step 4.

2. Put the identifier of the successor in place of the superseded one in every citation. The titles, sections, and case numbers cited stay as they are: each successor has those of the record it supersedes.

   - UC-55 → UC-59
   - BR-36 → BR-60
   - UI-22 → UI-57
   - UI-34 → UI-65
   - UI-37 → UI-61
   - UI-39 → UI-60
   - UI-49 → UI-66
   - UI-51 → UI-63
   - UI-54 → UI-64
   - UI-55 → UI-62
   - IO-47 → IO-57

3. Read what stands under each citation of a section whose words changed, and see that it does what the successor says: **UC-59: Get the model's answer in a Conversation**, Variation var 3; **BR-60: The default provider answers unless the user chooses another**, Rule; **IO-57: The events an Extension can follow**, Format and Each field: type; **UI-57: The view of one Conversation**, its words; **UI-63: The reply once a Conversation is stopped**, first case. These are new in the successors and not built here: the event types status and resumed, all that is said of resuming, the field of the view, the second case of UI-63, and the key C-c C-k of **UI-66: The command that stops a Conversation**. Where the code differs from a successor in any other way, stop and report it.

4. See that no superseded identifier is left in the six files, that only comments changed, and that `elk test` gives the count of step 1, with none failing.
