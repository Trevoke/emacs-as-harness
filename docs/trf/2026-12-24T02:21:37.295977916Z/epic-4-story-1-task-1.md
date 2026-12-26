---
carried-out: 4af4f4f
---

Questions 2 and 47 to 49 of epic-4.md are settled, in TRF-79. It rests on `docs/knowledge-base/confined-commands.org`, above all "A worktree can be used, and its repository not written, inside bubblewrap", "What a command finds missing inside", and "The output of a command, kept at both ends", and on `docs/knowledge-base/git-snapshots.org`, "A repository a model writes runs its commands". The tests follow `docs/knowledge-base/writing-tests.org`.

1. In `emacs-as-harness.el`, keep Git out of the repositories a command makes. Where `emacs-as-harness--prepare-tree` works on a Worktree, not on the Project itself, it leaves these out of `git add` as it does large files, by the same exclusion: (**UL-18: Snapshot**; **UC-36: Let a model run a project's commands**, Minimal guarantee.)
   - what `ls-files -o` names with a slash at its end, and what `ls-files -s` gives the mode 160000. Tried: with these left out nothing ran, and `git add` no longer gave up. A `.git` made in a folder whose files are tracked is in neither, and ran nothing;
   - a folder of new files that holds HEAD, objects, and refs, by the marks `emacs-as-harness--repository-made-p` has.
   They are given apart from the large files, and the review names them under its first line, as it does those. (**UI-142: The review of a Worktree's changes**.)

2. Add the four options of **DD-24: Command settings**, with its names and defaults, in the style of those there: `emacs-as-harness-command-seconds`, `-output`, `-environment`, and `-readable`. (**DD-24: Command settings**.)

3. In `emacs-as-harness-tools.el`, take out of `emacs-as-harness--try-arguments` what every Confined command has, and let it and step 4 both use that: the first options, the system's directories, the private `/tmp`, `/run`, and `/home`, and PATH with its links resolved. The try's own arguments stay as they are, in the same order. (**IO-95: What a Confined command can see**, Format and Each field: system; **IO-96: What the separate Emacs that tries an Extension can see**, Format.)

4. Give the arguments of bubblewrap for a command. After the common ones, in this order, since a later bind hides an earlier one:
   - an empty directory in the private `/home`, and HOME naming it; a file of the harness's own, with `localhost` for 127.0.0.1 and ::1, read-only as `/etc/hosts`;
   - each directory of `emacs-as-harness-command-readable` read-only, at the path the user gave, `~` expanded; one that is not there is passed over;
   - the Worktree, by its true name, writable; its `.git` file read-only; the Project's Git directory read-only, as `git rev-parse --path-format=absolute --git-common-dir` gives it in the Worktree, which is right where the Project is itself a linked worktree; and `--chdir` to the Worktree. last, over the files of settings in that directory, `config`, `config.worktree`, and those of submodules and of further worktrees, wherever they are: an empty file, or for `config` one of the harness's own with only what Git needs to read the repository, as its format and its extensions;
   - the variables `emacs-as-harness-command-environment` names, those that are set, with their value in Emacs itself and not in the Buffer that happens to be current; then `sh -c` and the command.
   (**IO-95: What a Confined command can see**, Format and Each field; **DD-24: Command settings**; **UL-17: Confined command**.)

5. Run it, as `emacs-as-harness--try-extension` runs its Emacs: through `emacs-as-harness--try-shell`, with `process-environment` nil, over a pipe, with a guarded filter and sentinel, and with its input closed at once. Share with that function what comes out simpler for it, and no more. (**ADR-26: Confine commands with bubblewrap**, Decision; **UC-36**, Main success scenario step 2; **BR-56: A provider's key goes to that provider alone**, Rule.)
   - No bwrap: the error "cannot run a command: bubblewrap (bwrap) is not installed". Nothing is run without it. (**BR-77: No command runs unconfined without the user's approval**, Rule.)
   - Over its time: end the process; what it had written is the result. (**UC-36**, Extension 2a; **BR-27: A stopped command leaves nothing running**, Example 2.)
   - The Conversation stopped: end the process with `emacs-as-harness--follow`, as read_code does. (**UC-36**, Extension 2b; **BR-27**, Example 1.)
   - More output than `emacs-as-harness-command-output`: the command goes on. Keep the first half and the last half, count the bytes between, and never hold more than twice the limit. (**IO-104: Arguments and results of run_command**, Each field: output.)

6. Give the content: "exit ", the status, a line break, and the output. The status is "stopped" where the time ended it. Decode as UTF-8 alone, not by guessing. "[number] bytes left out" stands on a line of its own where something was left out. (**IO-104**, Format and Each field: status and output.)

7. Declare the Tool run_command, effect `runs`, with the one parameter `command`. The parameter `unconfined` is put off with user story 2; until then a request with it gets "unknown argument: unconfined". (**IO-104**, Each field: description and command; **IO-40: The form that declares a Tool**.)

8. In `emacs-as-harness--carry-out`, let the harness's own function for run_command through where the Conversation works in its Worktree, and that one alone: another Tool that says `runs`, as an Extension's would, is refused as now, since the harness does not confine it. Its operation has a limit of its own, the command's seconds and the provider's together, so that the command's own end always comes first. (**BR-26: Commands run only in a Worktree**, Rule; **BR-44: A Tool's operation ends once, and in time**, Rule.)

9. In `emacs-as-harness--shown-messages`, put ": " and the first line of the result after the line of a run_command request that has a result. With an error, a refusal, or no answer the line stays as it is. It comes from the messages, so it is the same once the Conversation is resumed. (**UI-141: The view of one Conversation**, case 2.)

10. Write these tests, and no more. Those that run a command go into `test/emacs-as-harness-command-test.el`, which defines none where there is no bwrap, as `emacs-as-harness-try-test.el` does; name it in the Elkfile beside that one.
   - One table from command to content: output on both streams and exit 3; one that reads its input, which ends; one that kills itself, 137; one that prints a byte that is not UTF-8. (**IO-104**, Each field: status and output.)
   - A token in the Project's `config`, in a submodule's, and in a `config.worktree` is found by no command, `git config -l` and `grep -r` in the Git directory included, and `git status`, `diff`, and `log` work, in a repository with `extensions.worktreeConfig` or of the format 1 too. (**IO-95**, Each field: repository.)
   - In a Worktree with a changed file: a command sees the change, writes a file that is there afterwards, and `git status` and `git log` work; `git add` fails, and the Project's files, its index, and its branch are as they were. (**BR-26**, Example 1; **UC-36**, Minimal guarantee.)
   - One table of what a command cannot do: write beside the Worktree, list the Project's directory's files, another Worktree, or the user's home directory, write the Worktree's `.git`, reach a port open on 127.0.0.1 outside, read a variable of Emacs's environment that no setting names from `/proc/1/environ`. Each has beside it the same thing done outside, where it works. (**UL-17: Confined command**; **IO-95**, the paragraph on the writer.)
   - A directory named readable can be read and not written, a variable named is given, HOME is an empty directory, and a server started inside is reached at `localhost`. (**DD-24: Command settings**; **IO-95**.)
   - With a limit of one second, a command that prints, starts a child in the background, and waits: "exit stopped" and what it printed, and neither process is left. The same, stopped by the user: no process is left. (**BR-27**, Examples 1 and 2.)
   - With a small limit of output, a command that prints much: the beginning, the line with the number, the end. The number and the bytes kept add up to what was printed. (**IO-104**, Each field: output.)
   - With a mock provider, in the view: while the command waits for a file the test makes in the Worktree, the status is running, the line is `run_command [command]`, and a second Conversation is answered; then the line ends in ": exit 0", and the provider is sent the content. (**UC-36**, Main success scenario; **UI-141**, case 2.)
   - In `test/emacs-as-harness-worktree-test.el`, without bwrap, one table of folders in a Worktree: a repository without a commit, one with a commit, and one with HEAD, objects, and refs. Each is left out of the Snapshot and named in the review, and the other changes are in both. One row more has a gitlink in the index as its folder has it, a filter that writes a file, and a file changed to another text of the same length, since Git runs the filter only then: the file is not written. Look first that it is written without step 1. (**UL-18: Snapshot**; **UI-142: The review of a Worktree's changes**.)
   - In `test/emacs-as-harness-test.el`: without bwrap the error, and nothing is run. The rows there for a Tool that says `runs` stay. (**BR-77**, Rule; **BR-26**, Example 2.)

11. Try it once in a terminal Emacs with a HOME of its own, in a throwaway repository with a Makefile: have a Conversation that edits run `make check`, move about in another Buffer while it sleeps for five seconds, look at the line in the view, then review and merge. (**UC-36**, Main success scenario step 2.)

12. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-36: Let a model run a project's commands**.)
