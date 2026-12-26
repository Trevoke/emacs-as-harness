---
carried-out: false
---

What the review of 779d065 and 95b7b77 found. Above all: a merge writes [name]/[name].el of a listed Extension, and the next start of Emacs loaded it, though the user was never asked about that text, or had refused it. Steps 1 to 5 follow the records as they stand. Steps 6 to 10 are agreed by the record keeper, but for step 9, which is question 82; cite the records that settle them.

It comes after epic-5-story-7-task-2.md. It rests on `docs/knowledge-base/confined-commands.org`, `docs/knowledge-base/git-snapshots.org`, "Committing one file of a repository that has other changes", and `docs/knowledge-base/writing-tests.org`. Used, and not written anew (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision): `vc-git--cmds-in-progress`, and our own `emacs-as-harness--await`, `--replace-file`, `--try-extension`, and `emacs-as-harness-views--question`.

## From the records as they stand

1. No code. A command in the Extensions' Project can write neither in the harness's own directory nor to a loaded Extension's kept file: two rows in the table of `emacs-as-harness-try-has-commands-of-the-extensions-see-the-harness`, a `touch` in the one and an `echo ... >>` to the other. Both say yes where `--ro-bind` in `emacs-as-harness--libraries` becomes `--bind`. Point the first at a copy of the harness, or delete what it makes, so that a failing test leaves nothing in the repository. (**IO-78: What the separate Emacs that tries an Extension can see**, Format; **IO-95: What a Confined command can see**, Format and Each field: readable.)
2. Look at a file's size before it is read as an Extension: over 80000 bytes, which 20000 characters never are, signal "text is longer than 20000 characters". An optional argument of `emacs-as-harness--file-text` does it, for `--extension-text` and for step 9. The kept file is no longer read by `--check-load` once step 7 is in; it is still to be refused there where it is no regular file. (**IO-94: Arguments and results of the Tools that change Emacs**, Each field: text and error.)
3. `emacs-as-harness-build-extension` gives the root it has just made to `emacs-as-harness--new-conversation`, through an optional argument there and in `--in-project`, in place of having vc find it. (**UI-128: The command that has an Extension built**; **UC-86: Have a model build an Extension**, Main success scenario step 1.)
4. `emacs-as-harness--commit-extension` does nothing to Git while a merge, a rebase, or the like is unfinished there, but signals "finish or abort the [merge] in the Project of your Extensions first". The check is that of `emacs-as-harness-review--refuse-the-project`. Without it, `git add` marked the user's conflict as resolved. And where `git status --porcelain -- PATH` says nothing after the add, there is nothing to commit, and that is no failure. (**BR-17: User source state changes only by a change the user approved**, Rule and Example 3; **IO-80: Where the user's Extensions are kept**, the paragraph on the writer.)
5. No code. Let the Git settings file of the tests that make the Project have `commit.gpgsign=true` with `gpg.program=false`, and an `init.templateDir` that holds one file, which must not come into the Project's `.git`. (IO-80, the paragraph on the writer.)

## Agreed, the records to come

6. Keep the text the user last approved, in user-emacs-directory "emacs-as-harness/approved/" name ".el". It is written once the Extension has loaded, just before the list is; where either fails, the reply is that of UI-98, case 10. No Tool and no merge writes there: it is outside every Worktree and outside the Extensions' Project. At a start, `emacs-as-harness--load-kept` compares the kept file with it, and loads the text it compared. Where they differ, or no approved text is there, nothing of the Extension is loaded, and the reply says so:

       fork-button is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you.

   Where another Extension requires it, that one fails as in UI-98, case 7, with the error "fork-button's file is not the text you last approved". (**BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule; successors of **IO-80**, Format, **IO-82: Which Extensions are loaded when Emacs starts**, Each field: line, and **UI-98: The reply once an Extension is loaded, or not**.)
7. The question shows the diff against the approved text, and the whole text where there is none: `--check-load` gives the approved text, or "no version". A name counts as an Extension of the user's, and not as a library's, where there is an approved text of it, or where this Emacs has loaded the kept file itself, as the user's own `load-file` does. That a file of the name is in the Project no longer counts. (Successors of **UI-129: The question before an Extension of one file is loaded**, case 1, and **IO-94**, Each field: version and error.)
8. Where the commit after loading fails, add a line to the reply: 'Its file could not be committed: [the first line of the error].' List first, then commit, then say both. The commit of an earlier text, made before the file is replaced, stays silent. (Successor of **UI-98**.)
9. Question 82. The command `emacs-as-harness-load-extension` has the user's own edit loaded without a model. It asks for the name, from the folders of the Extensions' Project; tries the kept file as load_extension does, waiting for it, C-g ending the wait; shows the words of UI-129, without the line of keys, in a Buffer "*load [name]*"; and asks 'Load [name] as shown? (yes or no) '. After a yes it calls `emacs-as-harness--load-extension`, which loads, keeps, lists, and commits; after a no nothing changes. Every reply is one of UI-98. What it loads is the text it showed. (A new UI record; BR-31, Rule; **UL-13: Approval**, definition; **BR-66: The user is told what an Extension redefines**, Rule.)
10. Neither a command nor the try sees a directory that is, or holds, the harness's kept directory: add it, by its true name, to what `emacs-as-harness--try-libraries` leaves out. Today `~/.emacs.d` on the load-path is shown whole where the sessions are kept elsewhere. (Successor of **IO-78**, Each field: libraries, which IO-95, Each field: readable, goes by.)
11. In the guide: "A file you change after it was loaded has to be loaded again, before the merge: a start of Emacs loads only the text the user approved." (IO-80, Each field: guide.)

## Tests

12. Write these, and no more; each seen to fail first. Then run both test commands.
    - `emacs-as-harness-test--keep` writes the approved text too, since nearly every test means an Extension the user has; what is kept without approval is written plainly. On the copy this alone mended the tests of a start.
    - A table of a start, for a listed Extension: approved and unchanged, loaded; changed by a merge, not loaded, and said; no approved text, the same; changed, with a compiled file beside it, the same, and the compiled file is not loaded; required by another, both named. (Step 6.)
    - The question after a merge changed the file: the diff is against the approved text. A file org/org.el in the Project, never approved: "org is the name of a library Emacs has". (Step 7.)
    - The replies where the commit fails: no name in Git, where the tests there are now get the line; an unfinished merge, whose stages are all there afterwards. (Steps 4 and 8.)
    - The command: a no, after which a start still does not load it; a yes, after which it does; a text the try refuses, where nothing is asked. (Step 9.)
    - `emacs-as-harness-build-extension` with `vc-handled-backends` nil. (Step 3.)
    - A file of 80001 bytes is refused without being read: a stand-in for `insert-file-contents-literally` that signals. (Step 2.)
    - `~/.emacs.d` on the load-path, with the sessions elsewhere: neither it nor the kept directory is among the libraries. (Step 10.)

## Inferences

- What a list from before has: no approved text, so none of its Extensions is loaded at the first start with this, and each is said. The command of step 9 loads them, once for each. Taking the files as they are for approved would let through what a merge had already changed.
- An Extension the user takes off the list keeps its approved text. Put back on the list with the same file, it is loaded.
- The approved text, and not a hash or a commit: the question needs the text for its diff, and the commit can fail. The list keeps its form.

## Known, and left

- An Extension whose approved text loads a second file by its path, saying nothing where that file is missing, passes the try, and at a start loads that file as it then is, merged or not. The user saw the line that does so. The guide says that an Extension is one file.
- A merge that changes a loaded Extension's file says nothing of it; the next start does.
- Where the harness itself was put in `~/.emacs.d/emacs-as-harness/`, its directory is the kept directory, and no Extension can be tried: so it is today where the sessions are kept there too.
- C-g during the commit after loading leaves the Extension loaded and listed, and the model without a result.
