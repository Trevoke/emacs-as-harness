# Emacs as harness

An agent harness written in Emacs Lisp. A language model works inside the Emacs you have open: it reads your Buffers and files, shows you a table or a chart, edits in a Git worktree of its own, and can extend Emacs itself once you have read the code and approved it.

**[What it is, what it looks like, and how to try it](https://trevoke.github.io/emacs-as-harness/)**

[Try the interactive lesson](https://trevoke.github.io/emacs-as-harness/extend/) on how you extend your running Emacs with an LLM.

It is a prototype for one person and their own projects. It needs Emacs 31.1 and Git, and a model behind an OpenAI-style server. Commands and Extensions also need Linux with [bubblewrap](https://github.com/containers/bubblewrap), and the list of Conversations needs [ETAF](https://github.com/emacs-taf/emacs-taf).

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
