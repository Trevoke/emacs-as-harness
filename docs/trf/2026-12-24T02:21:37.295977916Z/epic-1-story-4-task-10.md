---
carried-out: 4e87d34
---

Two mends of step 1 of epic-1-story-4-task-9.md, from the review of 6a28522. The tests follow `docs/knowledge-base/writing-tests.org`.

## Steps

1. `emacs-as-harness--load-unless-loaded` refuses by the kind of file, not by `load-history`: a name that ends in .elc, or .elc.gz, is not loaded. Emacs has no entry there for a library whose load ended in an error, and its functions then point into the file all the same. A docstring's place always names an .elc; an autoload gives a name without a suffix. (**BR-85: apropos finds names in Emacs and refuses undeclared operations**, Rule; **IO-109: Arguments and results of the inspection Tools**, "its effect is reads".)
   - Test, seen failing first: a row in the test of task 9, a library whose .elc ends in an error, compiled anew; for apropos, and for describe_symbol of a function and of a variable.

2. `emacs-as-harness--loading-nothing-anew` does not bind `file-name-handler-alist`, but puts its entry in front, with "\\'" as its regexp, and takes it out under `unwind-protect`, as `emacs-as-harness--finding` does. A handler that a library adds as it is autoloaded meanwhile stays, and the user's own go on working. (**IO-109**, "its effect is reads".)
   - Test, seen failing first: a computed documentation that autoloads a library which adds a handler; afterwards that one is there, and the harness's is not, also after an error.

3. Correct the headings of `docs/knowledge-base/emacs-describing.org` on this. Run `elk test-4x`.
