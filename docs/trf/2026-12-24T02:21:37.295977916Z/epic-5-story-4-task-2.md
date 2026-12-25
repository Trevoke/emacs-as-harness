---
carried-out: 3a9cced
---

It comes after task 1. It rests on `docs/knowledge-base/emacs-loading-extensions.org`, "Which functions a file redefines" and "Functions redefined where the file loads libraries of its own". The tests follow `docs/knowledge-base/writing-tests.org`, and are skipped without bwrap as task 1 has it.

1. In `emacs-as-harness-try.el`, note the function cell of every symbol, and its advice that waits for a function, once the harness is loaded and before the text is. After the text, two lists go into the last line, as names: the functions changed, whose cell or waiting advice is another than the one noted; and the functions defined, which `load-history` has for the file. (**BR-66: The user is told what an Extension redefines**, Rule.)
   - What a library does that the text requires is not the text's doing. An advice around `require` compares the cells before the library loads, and notes them all anew after it. A function on `after-load-functions` notes the cells that were empty or an autoload, for a library that comes by an autoload.
   - The lists are given also where the text signals an error; they are then not used.

2. The outcome of a try that loaded carries the two lists. Write a function of its own for the running Emacs that makes of them the names the user is told, since task 4 calls it each time the question is read: every function changed; and of those defined, each the running Emacs has too, unless `symbol-file` says that it comes from the kept file of the Extension itself, where IO-80 has it. It gives them sorted, each once, and nil where there are none. (**BR-66: The user is told what an Extension redefines**, Rule and Examples 1 and 2; **IO-72: What an Extension can do with a Conversation**, Each field: redefines; **UI-100: The question before an Extension of one file is loaded**, case 2.)
   - The names come from the model's side. They are looked up with `intern-soft` and are otherwise strings; none is read as Lisp or interned.
   - A function that is defined and that only the running Emacs has is one of a package the separate Emacs did not load: loading the text would replace it.

3. Write these tests, and no more.
   - insert-date names none. (**BR-66: The user is told what an Extension redefines**, Example 1.)
   - One text that redefines emacs-as-harness-conversations with `defun`, one more function of the harness with `defalias`, and one with `fset`, and advises `find-file`: the four are named, and its own function is not. (**BR-66: The user is told what an Extension redefines**, Example 2 and Rule.)
   - A text that requires org and advises `org-mode` names org-mode alone. (**BR-66: The user is told what an Extension redefines**, Rule.)
   - A function the test has defined in the running Emacs alone is named where the text defines it. Where it comes from the kept file of that Extension, in a home of the test's own, it is not. (**BR-66: The user is told what an Extension redefines**, Rule, "that it did not define".)

4. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`, with bwrap on the PATH as task 1, step 7, has it. (**BR-66: The user is told what an Extension redefines**.)
