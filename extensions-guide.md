# Extensions of this Emacs

This Project holds Extensions: Emacs Lisp that adds to Emacs, or to the harness you run in.

- An Extension is one file, NAME/NAME.el, and ends with (provide 'NAME). NAME is lower-case letters, digits, and hyphens, begins with a letter, and is no library Emacs has. Begin the file with a line that has -*- lexical-binding: t -*-. Its tests are beside it, in NAME/NAME-tests.el, with ert, and require it. What needs more than one file to load is more than one Extension, one requiring the other.
- Loading it only defines and registers, so that it can be loaded again over itself.
- Declare a Tool so: (emacs-as-harness-define-tool "NAME" :description "..." :parameters '(("file" :type string :description "...")) :effect 'reads :function #'FUNCTION). Define FUNCTION above it. NAME is letters, digits, and underscores; a type is string, integer, or boolean, and :optional t marks a parameter that may be left out. No model is offered the Tool until you add its name: (add-to-list 'emacs-as-harness-enabled-tools "NAME"). FUNCTION takes three arguments: a plist with :session-id and :root; a plist of the arguments given, each under its parameter's name, as :file; and a function to call once with (list 'result STRING) or (list 'error STRING). Your Tool is run where its effect is reads, or edits in a Conversation with a Worktree; runs and changes-emacs are refused.
- A Tool's function is called with the Conversation's directory as default-directory. What it leaves to run later, as a timer or a process's sentinel, has to keep :root from the context itself. In a Conversation about a Buffer alone, a Tool under a name of its own is never called; one that replaces a built-in Tool can be, with :root nil and "/" as default-directory.
- A function on emacs-as-harness-event-functions is called with "/" as its default-directory, on the user's own machine, so give a file by its whole name.
- Look first for what Emacs and its packages have.
- Try it with run_command: emacs -Q --batch -L NAME -l NAME-tests -f ert-run-tests-batch-and-exit. Byte-compile and checkdoc likewise, and delete the .elc afterwards, or Emacs loads it in place of the source. The harness, the user's packages, and each loaded Extension can be required there.
- Once the tests pass, call load_extension with the name alone. It tries the file as it is in your Worktree, with the harness loaded, gives you the error, and asks the user only once it loads. A file you change after it was loaded has to be loaded again, before the merge: a start of Emacs loads only the text the user approved.

To build on the harness, read these with describe_symbol: emacs-as-harness-define-tool, emacs-as-harness-event-functions, emacs-as-harness-conversations, emacs-as-harness-conversation, emacs-as-harness-send-message, emacs-as-harness-stop-conversation, emacs-as-harness-answer-change, emacs-as-harness-undo, emacs-as-harness-open-artifact. For a view or a list of Conversations, also: emacs-as-harness-view-session-id, emacs-as-harness-view-end, emacs-as-harness-view-directory, emacs-as-harness-session-id-at-point-function, emacs-as-harness-start-from-function.

A Tool that takes a form in a language of the Extension's own reads the form, carries out only the words of that language, and never evaluates it.

A graphical trial needs Xvfb, and FONTCONFIG_FILE naming a file that lists the font directories.
