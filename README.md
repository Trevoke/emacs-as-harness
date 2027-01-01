# Emacs as harness

An agent harness written in Emacs Lisp. A language model works inside the Emacs you have open: it reads your Buffers and files, shows you a table or a chart, edits in a Git worktree of its own, and can extend Emacs itself once you have read the code and approved it. A Conversation is for a Project, which is a folder under version control, or about a single Buffer that is in none.

**[What it is, what it looks like, and how to try it](https://trevoke.github.io/emacs-as-harness/)**

[Try the interactive lesson](https://trevoke.github.io/emacs-as-harness/extend/) on how you extend your running Emacs with an LLM.

It is a prototype for one person and their own projects. It needs Emacs 31.1 or later, Git, and a language model on a server with an OpenAI-style API, on your machine or elsewhere. Commands and Extensions also need Linux with [bubblewrap](https://github.com/containers/bubblewrap). The list of Conversations is drawn with [ETAF](https://github.com/emacs-taf/emacs-taf), which is installed with it.

## Install

Emacs installs it from this repository. Evaluate this once, for example in `*scratch*`:

```elisp
(require 'package)
(add-to-list 'package-archives '("etaf" . "https://etaf.top/packages/") t)
(package-refresh-contents)
(package-vc-install "https://github.com/Trevoke/emacs-as-harness")
```

Then put this in your init file, with your server's address and model, and evaluate it or restart Emacs:

```elisp
(require 'package)
(add-to-list 'package-archives '("etaf" . "https://etaf.top/packages/") t)
(setq emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
      emacs-as-harness-model "your-model")
(emacs-as-harness-load-extensions)
```

If you had no init file, the install made `~/.emacs`; put these lines there.

Keep the last line even if you have no Extensions. It loads the harness before Emacs reopens your files, so that opening a file a model worked on can't start a program hidden beside it.

Now open a file of a project and run `M-x emacs-as-harness-start-conversation`. [The page](https://trevoke.github.io/emacs-as-harness/#try) has the other commands, what to do if your server needs a key, and how to install with quelpa.

For a later version, run `M-x package-refresh-contents`, then `M-x package-vc-upgrade` and give it `emacs-as-harness`. Conversations that are open go on. Restart Emacs when it suits you, so that all of it is the new version.

## What the model can see

Whatever the model reads goes to the server you chose, and into the Conversation's transcript, an Org file, normally in `~/.emacs.d/emacs-as-harness/sessions/`. If the server is on another machine, you are asked before the first message ever goes to its address. Once you agree, you are not asked again for that address, in later Conversations either, and you are not asked each time the model reads something. A proxy or tunnel that you reach on your own machine, such as at `localhost`, counts as your machine wherever it passes messages on, so you are not asked for it.

Each message takes with it all that was said and read in the Conversation before. Resume an earlier Conversation with another provider, with `C-u M-x emacs-as-harness-resume-conversation`, and all of that goes there. Without `C-u` your default provider answers; if it is on another machine and is not the one that answered last, you are asked first.

What it can reach depends on where you run `M-x emacs-as-harness-start-conversation`. A Buffer belongs to the Project its directory is in, which `M-x pwd` shows, whatever the Buffer holds: a mail Buffer you start with `C-x m` from a Project's file belongs to that Project. If your home folder is a Git repository, all in it that is in no other repository is one Project. When a Conversation is about one Buffer, you are asked for its first message with `User message about …`.

| | In a Project | In a Buffer that is in no Project |
|---|---|---|
| It is told | the names of your open Buffers, of this Project or not, and the Project's `AGENTS.md` | the name of that Buffer |
| It can read | the Project's files, and any open Buffer | that Buffer |
| It can look up | the names of all open Buffers, the value of almost any variable, such as the text you last copied, what a key runs, and the documentation and source of your Emacs libraries | the same, but of the variables only user options and those with a value of their own in that Buffer |
| It can change | your Emacs, one change at a time, each only once you approve it | nothing |
| It can use Tools you add | yes | only one that replaces a built-in Tool it has there |

A Conversation's own Buffer is named after the start of its first message, so the names of your Buffers tell the model how your other Conversations began.

To have files edited, use `M-x emacs-as-harness-start-change` in a Git repository. The model then works in a worktree, and your own files change only when you merge.

Some things are held back: the text of `.gpg` files, of the files `auth-sources` names, and of the minibuffer; and the value of a variable whose name contains `password`, `passwd`, `passphrase`, `secret`, `token`, `api-key`, `api_key`, `apikey`, `credential` or `authinfo`; and Emacs's environment variables, such as `OPENAI_API_KEY`. This goes by names, so it is not full protection. A password in another file, such as `.env`, in an ordinary Buffer, or in a variable with another name is read like any other text, and so is a key that your init file copied from the environment into such a variable. In a Project, the same goes for the Project's `.git/config`, where a remote's address may hold a token, and for the files Git ignores. A Conversation about a Buffer has no Tool that reads a Project's files. Commands the model runs, and Tools you add, are not checked for any of this. A Tool you add runs without a question if it declares that it reads, or, in a Conversation that can edit, that it edits, whatever its function does.

## In this repository

- `emacs-as-harness*.el`: the harness; `test/` has its tests
- [`docs/vision.org`](docs/vision.org): what it is meant to become
- [`AGENTS.md`](AGENTS.md): the records, which are the source of truth, and how to work with them
- [`docs/knowledge-base/`](docs/knowledge-base): what was learned from trials of Emacs, Git, bubblewrap and ETAF
- [`QA.org`](QA.org): a tour of what can be tried, and what is known to be missing
- `site/`: the page; `site-src/` has the sources of the lesson, takes the pictures of charts, and checks the page

## License

Copyright (C) 2026 Aldric Giacomoni. The harness is free software under the GNU General Public License, [version 3](LICENSE) or, at your option, any later version. Work by others that is quoted or included here, such as the sources in `docs/knowledge-base/` and the lesson's player, keeps its own terms.

Please don't train language models on this code. This is a request, not a condition of the license.
