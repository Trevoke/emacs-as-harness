---
carried-out: false
---

It is begun once questions 1 and 2 of epic-4.md are settled and their records stand: where a step names BR-26, UC-36, UL-12, IO-31, or IO-32, take the successor. It comes after epic 5's mends. It rests on `docs/knowledge-base/confined-commands.org`, above all "A command can write to the Project and change nothing in it", "What a command finds missing inside", and "The output of a command, kept at both ends". The tests follow `docs/knowledge-base/writing-tests.org`.

1. In `emacs-as-harness.el`, add the four options of **DD-15: Command settings**, with its names and defaults, in the style of those there: `emacs-as-harness-command-seconds`, `-output`, `-environment`, and `-readable`. (**DD-15: Command settings**.)

2. In `emacs-as-harness-tools.el`, take out of `emacs-as-harness--try-arguments` what every Confined command has, and let it and step 3 both use that: the first options, the system's directories, the private `/tmp`, `/run`, and `/home`, and PATH with its links resolved. The try's own arguments stay as they are, in the same order. (**IO-31: What a Confined command can see**, Format and Each field: system; **IO-78: What the separate Emacs that tries an Extension can see**, Format.)

3. Give the arguments of bubblewrap for a command. After the common ones, in this order, since a later bind hides an earlier one:
   - an empty directory in the private `/home`, and HOME naming it; `/etc/hosts` read-only, where there is one;
   - each directory of `emacs-as-harness-command-readable` read-only, at the path the user gave, `~` expanded; one that is not there is passed over;
   - the Project, by its true name, as `--overlay-src` and `--tmp-overlay`, and `--chdir` to it;
   - the variables `emacs-as-harness-command-environment` names, those that are set, with their value in Emacs itself and not in the Buffer that happens to be current; then `sh -c` and the command.
   Where the Project is or holds the user's home directory, signal the error "cannot run a command: the Project holds your home directory", since the home directory is private. (**IO-31: What a Confined command can see**, Format and Each field; **DD-15: Command settings**; **UL-12: Confined command**.)

4. Run it, as `emacs-as-harness--try-extension` runs its Emacs: through `emacs-as-harness--try-shell`, with `process-environment` nil, over a pipe, with a guarded filter and sentinel, and with its input closed at once. Share with that function what comes out simpler for it, and no more. (**ADR-11: Confine commands with bubblewrap**, Decision; **UC-36: Let a model run a project's commands**, Main success scenario step 2; **BR-56: A provider's key goes to that provider alone**, Rule.)
   - No bwrap: the error "cannot run a command: bubblewrap (bwrap) is not installed". Nothing is run without it. (**BR-25: No command runs unconfined without the user's approval**, Rule.)
   - Over its time: end the process; what it had written is the result. (**UC-36**, Extension 2a; **BR-27: A stopped command leaves nothing running**, Example 2.)
   - The Conversation stopped: end the process with `emacs-as-harness--follow`, as read_code does. (**UC-36**, Extension 2b; **BR-27**, Example 1.)
   - More output than `emacs-as-harness-command-output`: the command goes on. Keep the first half and the last half, count the bytes between, and never hold more than twice the limit. (**IO-32: Arguments and results of run_command**, Each field: output.)

5. Give the content: "exit ", the status, a line break, and the output. The status is "stopped" where the time ended it. Decode as UTF-8 alone, not by guessing. "[number] bytes left out" stands on a line of its own where something was left out. (**IO-32: Arguments and results of run_command**, Format and Each field: status and output.)

6. Declare the Tool run_command, effect `runs`, with the one parameter `command`. The parameter `unconfined` comes with user story 2; until then a request with it gets "unknown argument: unconfined". (**IO-32: Arguments and results of run_command**, Each field: description and command; **IO-40: The form that declares a Tool**.)

7. In `emacs-as-harness--carry-out`, let the harness's own function for run_command through, and that one alone: another Tool that says `runs`, as an Extension's would, is refused as now, since the harness does not confine it. Its operation has a limit of its own, the command's seconds and the provider's together, so that the command's own end always comes first. (**BR-26**, Rule; **BR-44: A Tool's operation ends once, and in time**, Rule.)

8. In `emacs-as-harness--shown-messages`, put ": " and the first line of the result after the line of a run_command request that has a result. With an error, a refusal, or no answer the line stays as it is. It comes from the messages, so it is the same once the Conversation is resumed. (**UI-110: The view of one Conversation**, case 2.)

9. Write these tests, and no more. Those that run a command go into `test/emacs-as-harness-command-test.el`, which defines none where there is no bwrap, as `emacs-as-harness-try-test.el` does; name it in the Elkfile beside that one.
   - One table from command to content: output on both streams and exit 3; one that reads its input, which ends; one that kills itself, 137; one that prints a byte that is not UTF-8. (**IO-32: Arguments and results of run_command**, Each field: status and output.)
   - In a Project with a changed file and an ignored one, a command sees both, writes a file, removes one, and runs `git add`; it finds what it wrote, the next command does not, and every file of the Project, `.git` among them, is as it was. (**BR-26**, Example 2; **UC-36**, Minimal guarantee.)
   - One table of what a command cannot do: write beside the Project, list the user's home directory, reach a port open on 127.0.0.1, read a variable of Emacs's environment that no setting names from `/proc/1/environ`, connect to a socket in the Project. Each has beside it the same thing done outside, where it works. (**UL-12: Confined command**; **IO-31**, the paragraph on the writer.)
   - A directory named readable can be read and not written, and a variable named is given. (**DD-15: Command settings**.)
   - With a limit of one second, a command that prints, starts a child in the background, and waits: "exit stopped" and what it printed, and neither process is left. The same, stopped by the user: no process is left. (**BR-27: A stopped command leaves nothing running**, Examples 1 and 2.)
   - With a small limit of output, a command that prints much: the beginning, the line with the number, the end. The number and the bytes kept add up to what was printed. (**IO-32**, Each field: output.)
   - With a mock provider, in the view: while the command waits for a file the test makes readable to it, the status is running, the line is `run_command [command]`, and a second Conversation is answered; then the line ends in ": exit 0", and the provider is sent the content. (**UC-36**, Main success scenario; **UI-110: The view of one Conversation**, case 2.)
   - In `test/emacs-as-harness-test.el`: without bwrap the error, and nothing is run. The row there for a Tool that says `runs` stays. (**BR-25**, Rule; **BR-26**, Rule.)

10. Try it once in a terminal Emacs with a HOME of its own, in a throwaway repository with a Makefile: move about in another Buffer while `make check` sleeps for five seconds, and look at the line in the view. (**UC-36**, Main success scenario step 2.)

11. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-36: Let a model run a project's commands**.)
