---
carried-out: 20c2e2056a4c9a398ebc2843a3689cc82216fad4
---

1. Write a test that list_buffers is declared with the description the record gives, no parameters, and the effect reads. Then declare the Tool in emacs-as-harness-tools.el with `emacs-as-harness-define-tool`, after the Tools there, so that it is enabled by default as they are. (**IO-50: Arguments and results of the inspection Tools**, Format, and Each field: description; **DD-19: Enabled Tools defcustom**, names.)

2. Write a test in which Emacs has a Buffer named notes.org that visits a file of the test's own, one that visits none, and one named ' *temp*', and the model requests list_buffers. The result holds one line for each of the first two, with its name, its major mode, and the file it visits, separated by tabs, the file empty for the second; no line names ' *temp*'. Assert those lines, not the whole content, since the Emacs that runs the tests has Buffers of its own. Then write the Tool's function from `buffer-list`, with each Buffer's name, `major-mode`, and `buffer-file-name`, in the order buffer-list gives. (**BR-11: list_buffers names Emacs buffers and refuses undeclared operations**, Rule and Example 1; **IO-50: Arguments and results of the inspection Tools**, Each field: content; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; knowledge base, Describing the running Emacs from Emacs Lisp, Listing Buffers.)

3. Extend that test: after the request, the current Buffer and the Buffers of Emacs, in their order, are as before. (**BR-11: list_buffers names Emacs buffers and refuses undeclared operations**, Rule; **BR-17: User source state changes only by a change the user approved**, Rule.)

4. Write a test that a list of more than 100,000 characters is cut after the last whole line that fits, with the last line the record gives. Buffers with long names make one; kill them when the test ends. Then give the content through `emacs-as-harness--cut-content`. (**IO-50: Arguments and results of the inspection Tools**, Each field: length.)

5. Write a test that a request for an operation that would edit a file, which list_buffers does not declare, is refused. Where the check there is already covers it for every Tool, add list_buffers to its test and write no code. (**BR-11: list_buffers names Emacs buffers and refuses undeclared operations**, Example 2; **BR-4: Undeclared operations are refused**, Rule.)

6. Run every test, and commit.
