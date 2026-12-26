---
carried-out: 4ebd019
---

An answer can be forked at also where a submodule, or a folder with an ignored file that Git tracks, took the place of a tracked file or folder. It mends what the review of 5fc112d found. It rests on `docs/knowledge-base/writing-tests.org`.

## Steps

1. In `emacs-as-harness--add-back`, `update-index` gets `--replace` beside `--add`, as `emacs-as-harness-review-merge` has it. (**UC-97: Fork a conversation with its files**, Success guarantee and step 2.)
   - Test, seen failing first with "appears as both a file and as a directory": two rows in the table of `emacs-as-harness-a-fork-has-the-files-as-they-were`, a submodule in the place of a tracked folder, and a folder with an ignored, tracked file in the place of a tracked file.
2. Run `elk test-4x`.
