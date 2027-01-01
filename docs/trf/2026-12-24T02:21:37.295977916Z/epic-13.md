---
reviewed: false
---

# User stories

This epic is TRF-116, accepted on 2027-01-01: the user installs the harness as an Emacs package, with ETAF, from its own repository, and each of its commands is there at once. UC-113: Install the harness; ADR-30: Ship the harness as one Emacs package, from its own repository; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core; IO-154: Where the user's Extensions are kept. Story 1, task 1 and story 2, task 1 are planned; each later task gets its plan once the one before is carried out. It stays in this folder, as epics 6 to 12 did.

Sizes: S changes words or one place, M a few functions and their tests, L would be split.

The order is the one below. Nothing of it is pushed before story 4, task 1 has passed: what is on the default branch is what a user gets, and the page is published by the same push. (**ADR-30**, Consequences.)

## User story 1: Have every command after the install

UC-113, Main success scenario steps 2 and 3, Success guarantee, and Extensions 2a and 2b; ADR-30, Decision and Consequences; ADR-31, Decision and Consequences; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision.

1. The header that says what the package needs, the autoloads, a `provide` for the Tools' file, and the tests left out where package-vc compiles. S. epic-13-story-1-task-1.md.

## User story 2: Have the guide to Extensions of the version installed

UC-113, Extension 1a; IO-154, Each field: guide and given.

1. The guide is replaced where it is still the one the harness gave, and committed alone. S. epic-13-story-2-task-1.md.

## User story 3: Read how to install it

UC-113, Main success scenario step 1 and Extensions 1a, 2a, and 2b; ADR-30, Decision; ADR-31, Consequences.

1. The README, the page, and QA.org, in the words given below. S.

## User story 4: Install it as a new user does

UC-113, whole. Each task is a trial by an agent, and writes no test: everyday tests use no network, program, or Git, and what Emacs and quelpa do with a package is theirs to test. No acceptance test is asked for.

1. Before the push, from a clone on the same machine: the page's own forms, copied from it, with `:fetcher git :url` in place of `:fetcher github :repo` and nothing else changed. S.
   - A new user, in a terminal: each form as the page has it, a restart, the init file as the page has it, M-x for each of the twelve commands, a Conversation with an answer, the list, and an Extension's Conversation.
   - The same without ETAF's archive, and with a header that asks for a later Emacs.
   - From the version that is on GitHub to the new one, with a Conversation open whose model is answering. The answer comes, the next message goes, and the list shows it. The guide is brought up to date where it was given, and stays where the user changed it.
   - With package-vc-install, and as a clone.
2. After the push: the page's forms from GitHub, with no word changed. A fault found here is mended by a task of its own, at once, since users have it. S.

The push itself is the record keeper's word.

What these trials need: `tar` on the PATH, and Git's certificates where the environment is emptied (`GIT_SSL_CAINFO` or the like). Without `tar` quelpa waits for ever, and without the certificates it fails to fetch MELPA's recipes and says nothing of it.

## The words of story 3

For the record keeper to read. They are true once stories 1 and 2 are pushed, and not before.

The record keeper, on 2027-01-01: Emacs's own `package-vc-install` comes first in README and site, and quelpa second, for those who use it. So the plan of story 3 turns the wording below around: the first form adds ETAF's archive alone and installs with `package-vc-install`, and a later version comes with `package-vc-upgrade`; MELPA, `tar`, the recipes, and `:upgrade t` are named where quelpa is. Where ETAF's archive is missing, the page says what each of the two does: quelpa installs nothing, and Emacs's own way fetches the harness and does not activate it. The trials of story 4 take both ways. They read the page again before it is pushed.

### README.md

In the fourth paragraph, "It needs Emacs 31.1 and Git" and what follows becomes:

> It is a prototype for one person and their own projects. It needs Emacs 31.1 or later and Git, and a model behind an OpenAI-style server. Commands and Extensions also need Linux with [bubblewrap](https://github.com/containers/bubblewrap). The list of Conversations is drawn with [ETAF](https://github.com/emacs-taf/emacs-taf), which is installed with it.

After that paragraph, a new section:

> ## Install
>
> Evaluate this once, for example in `*scratch*`. ETAF comes from its own package archive, and quelpa from MELPA; quelpa also needs `tar`.
>
> ```elisp
> (require 'package)
> (add-to-list 'package-archives '("etaf" . "https://etaf.top/packages/") t)
> (add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
> (package-refresh-contents)
> (package-install 'quelpa)
> (quelpa '(emacs-as-harness
>           :fetcher github :repo "Trevoke/emacs-as-harness"
>           :files ("emacs-as-harness*.el" "extensions-guide.md")))
> ```
>
> Then put this in your init file, with your server's address and model:
>
> ```elisp
> (setq emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
>       emacs-as-harness-model "your-model")
> (emacs-as-harness-load-extensions)    ; those you have approved
> ```
>
> Evaluate that too, or restart Emacs, and run `M-x emacs-as-harness-start-conversation`. [The page](https://trevoke.github.io/emacs-as-harness/#try) has the other commands, and what to do where your server needs a key.
>
> For a later version, evaluate the first block again with `:upgrade t` before its last parenthesis. Conversations that are open go on.
>
> Without quelpa: add ETAF's archive as above, then `(package-vc-install "https://github.com/Trevoke/emacs-as-harness")`. Or clone the repository, add its folder to `load-path`, install ETAF, and `(require 'emacs-as-harness-list)`.

### site/index.html

- The link in the bar and the button below the first heading: "Try it" becomes "Install it". The heading "Try it" becomes "Install it". Its id stays `try`, so that links to it hold.
- "There is no package to install." becomes "It is in no package archive: you install it from its repository."
- The list under "You need:":

> - Emacs 31.1 or later. We build and test it with 31.1, and an older Emacs won't install it.
> - Git, and `tar` for quelpa.
> - Linux with bubblewrap (`bwrap`), for running commands and loading extensions.
> - A model that can call tools, on a server with an OpenAI-style chat completions API, on your machine or elsewhere.

- From "Clone it:" to the form for the init file:

> Evaluate this once, for example in `*scratch*`. It adds two package archives, one for [ETAF](https://github.com/emacs-taf/emacs-taf), which draws the list of conversations, and one for quelpa, which installs packages from their repositories:
>
> (the form of the README)
>
> The first time, quelpa also fetches MELPA's recipes, about 45 MB. If Emacs says “Package `etaf' (version 0.3.27) is unavailable”, ETAF's archive is missing, and nothing was installed.
>
> Put this in your init file, with your server's address and model, and evaluate it or restart Emacs:
>
> (the form of the README, below the line `;;; -*- lexical-binding: t -*-`)

- After the form for a server that needs a key:

> For a later version, evaluate the first block again with `:upgrade t` before its last parenthesis. Conversations that are open go on.
>
> You can do without quelpa. Add ETAF's archive as above, and evaluate `(package-vc-install "https://github.com/Trevoke/emacs-as-harness")`. Or clone the repository, add its folder to `load-path`, install ETAF, and put `(require 'emacs-as-harness-list)` in your init file.

The rest of the section stays. The page is checked with site-src/check.mjs.

### QA.org

One section, with a box for each of these: install it by the page in a new home folder; run a command right after a restart; install a later version while a model answers.

## Inferred from the records

For inferences.md, under this epic:

- Every command but the one that lists loads the views, and with them the core and the Tools. Were only the core loaded, as by the line in the init file with no Extension listed, the command that starts a Conversation would be there, and no view. **UC-113**, Success guarantee, "loads what it needs itself"; **ADR-19**, Decision, by which the core cannot load the views itself.
- The list and ETAF are loaded by the command that lists, and by no other, so that a fault in ETAF does not keep the user from a Conversation. The list shows the Conversations opened before it was loaded. **ADR-31**, Consequences, "costs the user the list and the other panels, and nothing else".
- The line in the init file loads the harness itself, so nothing goes before it there. **IO-98: Which Extensions are loaded when Emacs starts**, Each field: line, "after the harness is loaded", with **UC-113**, Success guarantee.
- The version of ETAF needed at least is the one the tests run with, 0.3.27. **ADR-31**, Consequences.
- The guide is looked at wherever the harness makes or opens the Project of the Extensions: as the user has an Extension built, and as an Extension is loaded and committed. **UC-113**, step 1a1.
- A guide written before this epic has no text in `given`, so it counts as changed by the user and is not replaced. Once the user deletes it, the harness writes its own, and keeps that one up to date. **IO-154**, Each field: given and guide.
- The user is not told that the guide was replaced: no record has words for it, and the commit shows it.

## Done on 2027-01-01

Story 4, task 1 found what ae2ef4d and 800fb85 mended. The package was pushed at f68f058. Task 2, from GitHub with the page's forms unchanged: Emacs's own way and quelpa both install it, and the list and a Conversation work after a restart.
