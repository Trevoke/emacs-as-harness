---
carried-out: 3225594
---

The question about an Extension names a function as redefined only where the text redefines it, and not where its first call had Emacs compute it. It comes after epic-1-story-4-task-10.md. The diagnosis and its trials: scratchpad rev-seqgen. The tests follow `docs/knowledge-base/writing-tests.org`.

Emacs puts a stand-in in the cell of a generic function; the first call computes the real one and puts it there. `emacs-as-harness-try--collect` takes any changed cell for a redefinition, so a text that calls `seq-contains-p` as it loads, by drawing with ETAF say, was said to redefine it. Of Emacs's 103 generic functions, 95 had not been called yet.

## Steps

1. In the separate Emacs, keep what `cl--generic-make-next-function` computes, with the name of the generic function it is for, by an advice around it; `emacs-as-harness-try--collect` does not count a cell that holds one computed for that same name. (**BR-66: The user is told what an Extension redefines**, Rule and Example 1.) The names are internal to cl-generic; where a later Emacs has not got them, the advice does nothing, and the false names come back, with nothing hidden.
   - Test, seen failing first: two rows, a text that calls `seq-contains-p` names nothing, and one that calls it and then sets it with `fset` names it.
   - Put the fact into the knowledge base, beside "Which functions a file redefines".

2. Run `elk test-4x`.

## Known, and left

- A text that adds a method with `current-load-list` bound to nil is not named, nor, now, where it also calls the function; the user sees its lines.
- A text that calls a function which autoloads a library, as (org-mode) does, still has some of that library's functions named.
