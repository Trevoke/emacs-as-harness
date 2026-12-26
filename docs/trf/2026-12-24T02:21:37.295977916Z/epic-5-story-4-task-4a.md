---
carried-out: 0d30133
---

It comes after task 4 and before task 5. It adds the words TRF-63 has for what is built, and lets an Extension be tried with those that are loaded. It rests on `docs/knowledge-base/confined-commands.org`, "One file of a directory, shown alone inside bubblewrap". The tests follow `docs/knowledge-base/writing-tests.org`.

1. In every citation in the code and the tests, put BR-66 in place of BR-32, UI-94 of UI-92, UI-135 of UI-93, UI-96 of UI-88, IO-77 of IO-71, and IO-96 of IO-76. Titles, sections, and case numbers stay. `docs/knowledge-base/` cites none of them. The inferences and the proposals keep what they were written with. (**BR-66: The user is told what an Extension redefines**, Rule; **IO-96: What the separate Emacs that tries an Extension can see**, Each field: libraries.)

2. In the view's question, where `:redefines` has more than 20 names, give the first 20 and how many more: "It redefines: a, b and 1 more." with 21. `:redefines` itself keeps them all. (**UI-135: The question before an Extension of one file is loaded**, case 4; **BR-66: The user is told what an Extension redefines**, Example 3; **IO-92: What an Extension can do with a Conversation**, Each field: redefines.)

3. In `emacs-as-harness--load-extension`, where the check it makes first fails, tell the user "[name] did not load: [error]." and let the error go on to the model as now. (**UI-94: The reply once an Extension is loaded, or not**, case 11.)

4. Say after the line of each load_extension request what became of it, in one place for a Conversation of this Emacs and for a resumed one: where `emacs-as-harness--shown-messages` makes the line. (**UI-135: The question before an Extension of one file is loaded**, the paragraph on the line; **UI-141: The view of one Conversation**, case 3.)
   - It takes the Tool message that answers the call, and whether the user approved the call:

     | the answer                                                      | after the line                       |
     |-----------------------------------------------------------------|--------------------------------------|
     | a result                                                        | nothing                              |
     | the refusal "the user did not approve this change"              | ", refused"                          |
     | another refusal                                                 | ", not loaded"                       |
     | an error, not approved                                          | ", not loaded"                       |
     | an error, approved, in the two sentences IO-108 has for a file behind a symbolic link and for the name of a library Emacs has | ", not loaded" |
     | any other error, approved                                       | ", failed"                           |
     | none, while the Conversation is running or asking               | nothing                              |
     | none, otherwise, not approved                                   | ", not loaded"                       |
     | none, otherwise, approved                                       | nothing                              |

     (**IO-106: Tool interaction messages**, Each field: reason; **IO-108: Arguments and results of the Tools that change Emacs**, Each field: error; **BR-54: Every Tool call has an answer before the model is sent more**, Rule.)
   - The Conversation keeps the Tool calls the user approved. `emacs-as-harness--answer` adds the call, and no longer puts ", refused" or ", failed" after a load_extension's line itself; for set_variable and bind_key all stays as it is. (**UI-141: The view of one Conversation**, case 3.)
   - `emacs-as-harness--read-transcript` gives the approved calls of a transcript, from its Approvals section. The entries are in the order of the calls they answer. A provider can use one tool_call_id again, so an entry belongs to the first call, after the one before it, whose id is its tool_call_id and whose request in the transcript is its asked. An entry that fits no call is no fault. (**IO-61: Canonical transcript Approval encoding**, Each field: tool_call_id, asked, and answer, and the paragraph on the writer; **UC-95: Resume a conversation**, Main success scenario step 2.)
   - In a resumed Conversation the item stays a plain line, not a `:change`. (**IO-92: What an Extension can do with a Conversation**, Each field: tool-call-id and line.)

5. In `emacs-as-harness--try-arguments`, show the kept file of each Extension that is loaded, read-only, at the path it is kept at, and nothing else of its directory; the directory goes into EMACSLOADPATH after those of the libraries. (**IO-96: What the separate Emacs that tries an Extension can see**, Each field: libraries and variables; **IO-97: Where the user's Extensions are kept**, Format.)
   - Loaded are those whose kept path `load-history` has, and whose file is a regular file now: bubblewrap ends at once where a file it is to show is gone. A link is shown as the file it leads to.
   - The Extension that is tried is left out: a text that requires its own name must not get the version before, or it loads there and not here. (**BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)

6. Write these tests, and no more:
   - In the view, a question with 21 names, 20 of them and "and 1 more". (**UI-135: The question before an Extension of one file is loaded**, case 4.)
   - The kept file is put behind a link while the question stands; approved, the user reads the reply, nothing is loaded, and the line ends in ", not loaded". (**UI-94: The reply once an Extension is loaded, or not**, case 11.)
   - One Conversation with requests for load_extension that all have the tool_call_id "call_1": the try fails, the user refuses, the load fails, the check at the approval fails, one loads, and one is stopped while it is tried. The lines are the same before and after the Conversation is resumed, and while the last is tried its line has nothing after it. The try is a function of the test's. (**UI-135: The question before an Extension of one file is loaded**, "All three stay once the Conversation is resumed".)
   - With bwrap: a text that requires a loaded Extension and calls its function is tried without error, and reads no other file of that Extension's directory. One that requires an Extension whose kept file is gone gets an error in Emacs's own words, and one that requires none is still tried. One that requires its own name while a version is kept gets an error. (**IO-96: What the separate Emacs that tries an Extension can see**, Each field: libraries.)

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`, with bwrap on the PATH. (**UC-98: Have a model write an Extension of one file**.)
