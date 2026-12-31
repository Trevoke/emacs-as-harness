---
carried-out: 8372dd5
---

A message is written and sent without a pause of some 37 ms for each text in it. What is written and sent stays the same.

## What was looked at first

Run in GNU Emacs 31.1, `emacs -Q --batch`, on 2026-12-31. `emacs-as-harness--unicode` puts U+FFFD for what is no Unicode character, by a regular expression with ranges of millions of characters.

- Matching is quick; compiling is not. Emacs compiles the expression anew each time it has fallen out of its small cache: 36.8 ms with `case-fold-search` t, 10.7 with nil. From the cache it takes 0.004. (50 calls each on nine letters, 25 other expressions matched before each call to empty the cache.)
- A text of ASCII alone has nothing to replace, and `"[^[:ascii:]]"` tells so.
- For 19 texts the function below gave what today's gives, properties and `multibyte-string-p` included, with `case-fold-search` t and nil: the characters 7F, 80, E9, D7FF, D800, DFFF, E000, FFFF, 10FFFF, 110000, 3FFF7F, 3FFF80, and 3FFFFF, each between two letters; an empty text; one with a null character; two unibyte ones, one with the byte 255; and two with a property.
- 78 tests that use nothing outside, every sixth of those, took 5.7 seconds in place of 8.0. `raw-api-start-reads-a-text-as-it-was` took 1.5 in place of 8.6.

## Steps

1. A test in test/emacs-as-harness-test.el, over a table of the 19 texts above, each with what the function gives, written out. Compare the properties and `multibyte-string-p` too. (**IO-146: OpenAI-style raw API interaction messages**, Each field: content; **IO-138: Canonical transcript message encoding**, Each field: content.) It passes before the change, since nothing in behaviour changes: see it fail with the end of one range moved by one, and then with the look for ASCII turned about.

2. `emacs-as-harness--unicode`, in emacs-as-harness.el: a text of ASCII alone is given back at once, multibyte and without properties, as today. Any other goes through the expression as it is, with `case-fold-search` bound to nil. Its citation stays.

3. Emacs Lisp HTTP and JSON interfaces, "What json-serialize gives", or a heading beside it: that a regular expression over a wide range is slow to compile, with the figures above and the lines that show them. Run them before writing the output.

4. Run `elk test` and `elk test-4x`. Write into the commit's message the time of `test-4x` before and after. About 24 seconds of the four processes together are expected, and so 6 of the run; more, if the tests with Git and the server gain as those measured did.

## Known, and left

- A text with an accent or an emoji still takes the 10.7 ms where the expression has fallen out of the cache.
