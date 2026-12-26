# Extensions of this Emacs

This Project holds Extensions: Emacs Lisp that adds to Emacs, or to the harness you run in.

- An Extension is one file, NAME/NAME.el, and ends with (provide 'NAME). NAME is lower-case letters, digits, and hyphens, begins with a letter, and is no library Emacs has. Begin the file with a line that has -*- lexical-binding: t -*-. Its tests are beside it, in NAME/NAME-tests.el, with ert, and require it. What needs more than one file to load is more than one Extension, one requiring the other.
- Loading it only defines and registers, so that it can be loaded again over itself.
- Look first for what Emacs and its packages have.
- Try it with run_command: emacs -Q --batch -L NAME -l NAME-tests -f ert-run-tests-batch-and-exit. Byte-compile and checkdoc likewise, and delete the .elc afterwards, or Emacs loads it in place of the source. Neither the harness nor the user's packages are there, so an Extension that requires one of them does not load there yet.
- load_extension, with the name and the whole text of the file as it is, tries it with the harness loaded, gives you the error, and asks the user only once it loads.

To build on the harness, read these with describe_symbol: emacs-as-harness-define-tool, emacs-as-harness-event-functions, emacs-as-harness-conversations, emacs-as-harness-conversation, emacs-as-harness-send-message.

A Tool that takes a form in a language of the Extension's own reads the form, carries out only the words of that language, and never evaluates it.

A graphical trial needs Xvfb, and FONTCONFIG_FILE naming a file that lists the font directories.
