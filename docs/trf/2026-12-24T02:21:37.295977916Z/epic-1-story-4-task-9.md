---
carried-out: 6a28522
---

Mends of what the review of bf29205, apropos and read_library, found. The tests follow `docs/knowledge-base/writing-tests.org`. Trials: scratchpad rev-apropos-trial, whose folder holds named pipes: open nothing there.

## Steps

1. Finding names loads nothing, also where a library was compiled anew since it was loaded. (**BR-85: apropos finds names in Emacs and refuses undeclared operations**, Rule.)
   - A compiled function or variable keeps its docstring as a place in its .elc. Where that file was written anew, Emacs's `documentation` loads it whole and tries again. Around the reading of the documentation alone, bind `file-name-handler-alist` to one handler for every name, for the operation `load` alone, that returns nil, in the form `emacs-as-harness--load-required` has. `apropos` itself is required before.
   - Do the same where describe_symbol reads documentation: it has the same fault. (**IO-109: Arguments and results of the inspection Tools**, "its effect is reads".)
   - Documentation that Emacs then cannot get, or that begins with "Cannot open doc string file", counts as none: "not documented". (**IO-109**, Each field: content.)
   - Test, seen failing first: a library compiled and loaded, then compiled anew from a changed source that sets a variable; after apropos and describe_symbol the variable is unbound. One row where the .elc is gone.
   - Put the fact into `docs/knowledge-base/emacs-describing.org`.

2. A search ends in time. (**BR-44: A Tool's operation ends once, and in time**, Rule and Example 2.)
   - The limit is a timer, which does not run while Emacs matches. Go through the symbols, and through the names of libraries, with `string-match-p` one at a time, and end with an error once the limit the harness has for a Tool is past; the model gets the words it gets for any Tool that is late. Case and syntax are as `apropos-internal` has them.
   - Test: a query that is slow on many names, as ".*.*.*.*!", with a short limit, ends in about that time.

3. The part of `emacs-as-harness-load-extension-takes-the-text-as-it-is` on text/enriched tests nothing, since its text is now refused first. Take it out with its `unwind-protect`, and around the loop over the three cases bind `format-alist` with an entry more, whose regexp is ";; -\\*-", and whose function to decode deletes the first line and changes the text. Break `emacs-as-harness--load-text` once to see all three fail. (**BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)

4. Where no directory of `load-path` can be used, read_library says "no library [target]", and does not look in the current folder. (**BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations**, Rule and Example 3.) One row in its table.

5. Less code, with no change in what it does: the check of the regular expression against an empty text goes, unless step 2 needs it; `--library-text` and `--read-library` become one function; the regular expression of the suffixes is made in one place.

6. Run `elk test-4x`.

## Known, and left

- An expression that takes very long on a single name still holds Emacs until C-g, as M-x apropos does; only a separate Emacs would end it.
- A library counts as loaded where one of the same file name is, from wherever it was loaded.
- A variable that only the current Buffer has is named; its value is not.
- A library's file is not looked at again after it was read, as read_file does it: a link changed in that moment would be followed.
- Step 1 as built: the handler refuses only a file that is loaded already, since describe_symbol needs what Emacs autoloads for it. A docstring points only into a loaded file.
- Where another docstring now stands at the old place in a file compiled anew, Emacs gives that one, and nothing says so.
- The time limit in the search of library names has no test of its own: a slow query ends at the symbols first.
