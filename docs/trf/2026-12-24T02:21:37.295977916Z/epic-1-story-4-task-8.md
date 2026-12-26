---
carried-out: bf29205
---

A model can read the source of any library Emacs can load, with the read-only Tool read_library, and the question about another machine says so. load_extension refuses a text without the lexical-binding line (TRF-90, `docs/proposals/apropos-draft.org`). The last is of the user stories of Extensions, epic-5-story-7.md, and goes with this since it is a few lines.

It comes after epic-1-story-4-task-7.md, whose first step moves the citations. It rests on `docs/knowledge-base/emacs-describing.org`, headings "Finding names and libraries" and "Telling a file of passwords by its path", and on `docs/knowledge-base/writing-tests.org`. Steps 1 to 4 were tried on a copy of f2b57a8, where they came to some 60 lines without comments.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- `find-library-name` finds /etc/passwd for "/etc/passwd", COPYING for "COPYING", and the source in another directory than Emacs would load from. So `locate-file`, on which it rests, is called with the suffixes Emacs loads.
- `zlib-decompress-region` uncompresses an .el.gz; the way through `insert-file-contents` needs the file handlers, which the harness's Tools turn off.
- `hack-local-variables-prop-line` reads the line with lexical-binding, also as the second where the first begins with #!.
- The harness has what read_file and read_buffer do about lines, length, and passwords.

## Steps

1. Take two parts out of what is there, with no change in what it does. (**IO-109: Arguments and results of the inspection Tools**, Each field: lines, length, and content.)
   - From `emacs-as-harness--read-project-file`, the four errors for a file that is not there, is no file, cannot be read, or may hold passwords.
   - From `emacs-as-harness--read-buffer`, the lines asked for of the current Buffer, with the errors of `emacs-as-harness--check-lines`.

2. Find the library, with `file-name-handler-alist` nil. Take .el off the end of the target, and look for it with `locate-file` in the directories of epic-1-story-4-task-7.md, step 5, with the suffixes of `get-load-suffixes`. (**BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations**, Rule and Example 3; **IO-109**, Each field: target, and the paragraph on the writer.)
   - Give `locate-file` the predicate `file-regular-p`. Without one it opens the file, and a named pipe holds Emacs up for good.
   - What is found, without its suffix, has to end with "/" and the name as it was given. If not, or where nothing is found, the error is 'no library [target]'. This one check keeps out an absolute name, "~/x", "../x", "org/../x", "org/.", and an empty name, for which `locate-file` otherwise gives lisp/image.el.
   - The source is beside what was found: .el, or else .el.gz. With neither, the error is '[target] has no source'.
   - Do not look where a link leads: the name may not lead out, but a file in the directory may be a link, as some package managers make them, and Emacs loads it.

3. Read it. (**BR-86**, Examples 1 and 4; **ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision; **IO-109**, Each field: lines, content, and length.)
   - First the errors of step 1. The one for passwords follows links.
   - Put the bytes in a temporary Buffer, uncompress them where they are an .el.gz, and give read_file's error '[target] is not text' where they hold a null character. Decode with `emacs-as-harness--decode`, and take the lines from there.
   - Declare the Tool, with the record's descriptions, beside apropos.

4. Refuse a text without the line. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error.)
   - A small function says whether Emacs finds it: the text begins with ";", or its second line does where the first begins with #!, and `hack-local-variables-prop-line` gives a lexical-binding that is not nil. Keep its messages from the user, and take an error of its for none found.
   - `emacs-as-harness--check-load` gives the record's error after that of `emacs-as-harness--check-extension`, for a new request of a model and for the user's own command `emacs-as-harness-load-extension` alike, which then says '[Extension] did not load: [error].' (**UI-144: The command that loads an Extension's file as it is now**, case 2; the record keeper agreed to this with TRF-90). So the text is not tried, and the user is not asked. A start of Emacs, and a load of the version before, go on as now: an Extension approved without the line still loads.

5. In `emacs-as-harness--agree-p`, 'It can be sent any Buffer, variable, library, or Project file.' (**UI-146: The question before a provider on another machine is used**.)

6. Write these tests, and no more.
   - The declaration, as for read_buffer. (**IO-109**, Each field: description and parameter descriptions.)
   - One table of a target, the lines, and what is given, over a folder of the test's own in front of `load-path`. The files: an .el with a letter that is not ASCII, an .el.gz with an .elc, an .elc alone, a library in a folder below, a link to an .el elsewhere, one auth-sources names, a link to a file named .gpg, one with a null character, one of 100001 characters, a COPYING, and an .el outside. The rows: each of them, the first with .el and with lines too, the outside one by "../" and by its absolute name, an empty name, and one that is not there. Nothing is loaded afterwards. Make the .el.gz with `zlib` data written out in the test, or with gzip. Write the .gpg with `file-name-handler-alist` nil, or Emacs starts gpg and waits. (**BR-86**, Examples 1, 3, and 4; **IO-109**, Each field: target, lines, content, and length, and the paragraph on the writer.)
   - A table of texts and whether the line is found: as the record gives it; with a title before and "t -*-"; second after #!; second after a comment; nil in place of t; after code on the first line; none. (**IO-108**, Each field: error.)
   - In the table of `emacs-as-harness-try-says-why-a-file-of-the-worktree-is-not-taken`, a row of a file without the line. (**IO-108**, Each field: error.)
   - The user's own command, with a kept file that lacks the line: its reply, and nothing is asked or loaded; and a start still loads one approved before without it. Put both where the tests of that command and of the start have a table already. (**UI-144**, case 2; **IO-108**, Each field: error.)
   - Change the four questions quoted in `test/raw-api-request-test.el`. (**UI-146**.)

7. Give the line to the texts of Extensions in the tests that have a model ask for them. In the trial these failed for the want of it, one in `test/emacs-as-harness-try-test.el` and 25 in `test/emacs-as-harness-views-test.el`:
   - `emacs-as-harness-try-loads-what-was-shown-where-the-file-changes`;
   - `views-scroll-on-until-the-end-of-a-question-has-been-in-sight`;
   - `views-take-no-line-partly-in-sight-for-seen`;
   - `views-count-the-second-anew-after-a-press-that-only-scrolled`;
   - `views-keep-point-on-a-question-as-they-scroll-on`;
   - `views-have-the-end-of-each-question-seen-for-itself`;
   - `views-take-nothing-that-keys-kept-from-being-drawn-for-seen`;
   - `views-have-the-start-of-each-question-seen-for-itself`;
   - `views-drop-the-keys-that-wait-after-a-press-that-only-scrolled`;
   - `views-approve-a-question-whose-end-was-in-sight-before`;
   - `views-name-the-first-20-of-what-an-extension-redefines`;
   - `views-tell-that-the-check-made-at-the-approval-failed`;
   - `views-keep-what-became-of-each-extension-once-resumed`;
   - `views-load-nothing-of-an-extension-the-user-refuses`;
   - `views-ask-nothing-about-an-extension-that-cannot-be-tried-or-does-not-load`;
   - `views-drop-the-try-of-a-conversation-that-is-stopped`;
   - `views-ask-again-where-another-conversation-loaded-that-name`;
   - `views-show-a-long-extension-whole-with-its-escapes-and-marks`;
   - `views-name-what-an-extension-redefines-as-it-is-when-read`;
   - `views-resume-a-conversation-that-approved-an-extension`;
   - `views-show-what-a-new-version-changes-and-hide-no-line`;
   - `views-show-that-an-extension-is-tried`;
   - `views-give-the-first-line-of-why-an-extension-was-not-loaded`;
   - `views-show-and-check-the-texts-as-they-are`;
   - `views-show-the-diff-against-the-approved-text-where-the-file-was-merged`;
   - `views-show-a-character-of-no-width-in-a-text-as-an-escape`.

   A line more moves what a test says of line numbers and of what is in the window. The tests of the user's own command need the line too, but for the new row; those that call `emacs-as-harness--load-extension` or `emacs-as-harness--try-extension` themselves only where they fail for the want of it.

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- Where the directory Emacs would load from has the compiled file alone, the answer is "has no source", also where a later directory has an .el.
- lexical-binding with another value than nil or t, such as yes, is taken, as Emacs takes it.

## Known, and left

- A file is decoded as read_file does it, without a look at a coding named in its first line.
- A line that Emacs reads though its closing -*- is missing is refused; the error says how to write it.
- A library is read whole before its lines are taken: org, of 894489 characters, took 0.05 seconds.
