---
carried-out: ebfb884
---

What the second look at approved Extensions found (c7fc900). Line numbers are of emacs-as-harness-tools.el there; the reviewer's trials are in `rev-e5s7c/lab` under the scratchpad. Each step begins with its rows in the table of a start, seen to fail.

1. A `require` in a form that runs as an ordinary library has just been loaded, as `with-eval-after-load` has it, is held to the approval as any other: an approved Extension is loaded, one not approved is refused (2561-2567). (**IO-98: Which Extensions are loaded when Emacs starts**, Each field: line; **BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
2. A path is expanded as `load` does it, `$VAR` and `//` too, before it is told whether it lies in the Extensions' Project (2550). (**BR-31**, Rule.)

## Known, and left

- A whole path that ends in .el.gz, with auto-compression on, is loaded unchecked where the user approved a line that names it.
