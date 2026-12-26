---
carried-out: 467882e
---

Two low faults left by ebfb884; line numbers are of emacs-as-harness-tools.el there. The reviewer's trials are k1.el and k2.el in `rev-e5s7c/lab` under the scratchpad. Each begins with a row or a test seen to fail.

1. A look for libraries within another one leaves the outer one's advice in place: it is taken off only by the call that put it on (2589-2592). (**IO-98: Which Extensions are loaded when Emacs starts**, Each field: line; **BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
2. In an approved load, an Extension that requires one not approved is told of in the words of the error's data, without quotes, to the user and to the model (2762), as a start does it (2849). (**UI-134: The reply once an Extension is loaded, or not**, cases 2 and 16.)
3. Two lessons for the knowledge base: `make-temp-file` given a text says 'Wrote …' where Emacs is not in batch, so no batch test shows it; and a line `#*#` in a .gitignore is a comment, `\#*#` is the pattern.
