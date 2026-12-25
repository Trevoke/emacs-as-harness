---
carried-out: bdd79bc
---

It comes after task 5 and rests on no other work under way. It rests on `docs/knowledge-base/emacs-loading-extensions.org`, "Which directory Emacs uses, and what making .emacs.d does to it". The tests follow `docs/knowledge-base/writing-tests.org`. Four places name `~/.emacs.d/`: `emacs-as-harness-session-root` and `emacs-as-harness--agreements` in `emacs-as-harness.el`, and `emacs-as-harness--extension-file` and `emacs-as-harness--extensions-list` in `emacs-as-harness-tools.el`.

1. In every citation in the code and the tests, put IO-80 in place of IO-34, IO-81 of IO-36, IO-82 of IO-79, and DD-22 of DD-4. Titles, sections, and case numbers stay. No file of `docs/knowledge-base/` cites any of them. (**IO-80: Where the user's Extensions are kept**, Format.)

2. In `emacs-as-harness.el`, before the first defcustom that needs it, make one variable that holds the directory of what the harness keeps: `emacs-as-harness/` in `user-emacs-directory`. (**IO-80: Where the user's Extensions are kept**, Each field: user-emacs-directory, "Its value as the harness is loaded holds"; **DD-22: Session storage root defcustom**, SessionStorageRoot doc comment.)
   - It is a `defvar`, not a `defconst`, so that loading the harness again leaves its value, though the user has changed `user-emacs-directory` since.
   - Its value is expanded, then abbreviated with `abbreviate-file-name`, so that the user is shown `~/.emacs.d/...` as now, and a directory given with `--init-directory` or in the init file in the same form.

3. Use it in the four places. The default of `emacs-as-harness-session-root` is `sessions/` in it; a value the user has set stays. In `emacs-as-harness--extension-file`, join the path without putting the directory into a string `format` reads, since its name can hold a `%`. No file is moved, looked for in another directory, or told of. (**IO-80: Where the user's Extensions are kept**, Format; **IO-81: Where agreements to providers are kept**, Format; **IO-82: Which Extensions are loaded when Emacs starts**, Format; **DD-22: Session storage root defcustom**, SessionStorageRoot doc comment; **BR-38: Session storage root is configurable through a defcustom**, Rule.)

4. In the tests, take the paths from the variable of step 2, bound where a test has a home directory of its own, in place of `~/.emacs.d/` written out. A test that binds `user-emacs-directory` for the harness's files has no effect any more. The words shown to the user stay written out, with the variable bound to `~/.emacs.d/emacs-as-harness/`. (**UI-48: The reply where an agreement to a provider cannot be kept**; **UI-97: The reply once an Extension is loaded, or not**, case 8.)

5. Write these tests, and no more:
   - A separate Emacs whose home directory has its configuration in `~/.config/emacs` alone, without XDG_CONFIG_HOME, and whose init file loads the harness. It keeps an agreement, the file of an Extension, the list, and a transcript, each with the harness's own function. All four are under `~/.config/emacs/emacs-as-harness/`, `~/.emacs.d` is not there, and a second Emacs started the same way has read its init file. `--batch` and `-Q` read no init file, so both are started in a terminal of their own, as the knowledge base has it. (**IO-80: Where the user's Extensions are kept**, Format; **IO-81: Where agreements to providers are kept**, Format; **IO-82: Which Extensions are loaded when Emacs starts**, Format; **DD-22: Session storage root defcustom**, SessionStorageRoot doc comment.)
   - A separate `emacs -Q --batch` that sets `user-emacs-directory` to a directory with a `%` in its name, loads the harness, sets it to another, and loads the harness again: the four paths are in the first, and the three shown begin with `~`. (**IO-80: Where the user's Extensions are kept**, Each field: user-emacs-directory.)

6. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**IO-80: Where the user's Extensions are kept**; **DD-22: Session storage root defcustom**.)
