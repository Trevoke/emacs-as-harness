---
carried-out: 7569b33 800fb85
reviewed: 800fb85
---

A new Emacs user reads how to install the harness, and the forms on the page work as they stand.

The pages are true once stories 1 and 2 are on the default branch. Nothing of this is pushed before story 4, task 1 has passed. (**ADR-32: Ship the harness as one Emacs package, from its own repository**, Consequences. It stands in place of ADR-30.)

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Run on 2027-01-01 in GNU Emacs 31.1, with an emptied environment and throwaway HOMEs, on a clone of 1d9ba07 with the lines of story 1. Git took that clone in place of GitHub (`url.….insteadOf` in the throwaway .gitconfig), so each form was run as the page has it. ETAF and quelpa came from their own archives.

| Tried | What came of it |
|---|---|
| the first block, in a terminal Emacs | ETAF 0.3.33 and the harness installed in about 20 seconds; the commands are there at once |
| the block for the init file, a restart, M-x emacs-as-harness-list-conversations | no warning; the harness is loaded at start, and ETAF by the list |
| `M-x package-vc-upgrade` | the new version is in use without a restart |
| the same while a model answers | the answer came whole, and the next message was answered |
| a later version that needs a package only ETAF's archive has, that archive in the init file | installed |
| the same without the archive in the init file | not turned on; at the next start the init file stops at `emacs-as-harness-load-extensions`. So the init block has the archive too |
| the first block without ETAF's archive | "Failed to install the following dependencies: etaf ((0 3 27))"; fetched, not turned on. The whole block again, and yes to "Overwrite previous checkout for package ‘emacs-as-harness’?", mended it |
| a header that asks for Emacs 32.1 | the same words with `emacs`, **and the harness is installed and loaded all the same**, after a restart too |
| `M-x package-vc-install` with the address | it works, but Emacs names the package `as-harness`. So the page gives the form, and not the command |
| quelpa: the block; again with `:upgrade t`; without ETAF's archive | installed; upgraded; "Package ‘etaf’ (version 0.3.27) is unavailable", and nothing installed |
| a file of a Worktree with a repository planted beside it, reopened by desktop | with the line `(emacs-as-harness-load-extensions)` in the init file nothing ran; without it the planted program ran |

The page with the words below passed site-src/check.mjs. site/index.html has no source in site-src: it is changed itself.

## Steps

1. README.md: the paragraph that begins "It is a prototype for one person" becomes the text under "README.md" below, with its new section. (**UC-113: Install the harness**, Main success scenario steps 1 to 3, and Extension 1a; **ADR-32**, Decision.)

2. README.md, "What the model can see": after "and all of that goes there." comes: "Without `C-u` your default provider answers; if it is on another machine and is not the one that answered last, you are asked first." (**UI-138: The question before another provider answers a resumed Conversation**.)

3. site/index.html (**UC-113**, Main success scenario step 1 and Extensions 1a, 2a, and 2b; **ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core**, Consequences; **ADR-32**, Consequences):
   - The three links "Try it", in the bar, under the first heading, and in the contents, become "Install it". The id `try` stays, so links to it hold.
   - "There is no package to install." becomes "It is in no package archive yet. You install it from its repository."
   - From the heading "Try it" up to "Know what you share before you send the first message." stands the text under "site/index.html" below. What follows stays.

4. QA.org:
   - A section before "In real use", as under "QA.org" below. (**UC-113**.)
   - Under the box "Ask, in any Conversation: "Write an Extension insert-date …"", which keeps its words and its tick, the line `  Now: in a Conversation for a Project.` (**UC-112**, which that section names.)

5. extensions-guide.md, where a Tool is declared: after the form that ends in `:function #'FUNCTION).` comes "Define FUNCTION above it." (**IO-150: The form that declares a Tool**.)

6. Run `node site-src/check.mjs`, with a folder for its pictures, and look at the section at 390 and 1440 pixels. Copy each form from the page in a browser, not from this file, and evaluate it in a throwaway HOME. Run `elk test-4x`, since tests read the guide.

## README.md

> It is a prototype for one person and their own projects. It needs Emacs 31.1 or later, Git, and a language model on a server with an OpenAI-style API, on your machine or elsewhere. Commands and Extensions also need Linux with [bubblewrap](https://github.com/containers/bubblewrap). The list of Conversations is drawn with [ETAF](https://github.com/emacs-taf/emacs-taf), which is installed with it.
>
> ## Install
>
> Emacs installs it from this repository. Evaluate this once, for example in `*scratch*`:
>
> ```elisp
> (require 'package)
> (add-to-list 'package-archives '("etaf" . "https://etaf.top/packages/") t)
> (package-refresh-contents)
> (package-vc-install "https://github.com/Trevoke/emacs-as-harness")
> ```
>
> Then put this in your init file, with your server's address and model, and evaluate it or restart Emacs:
>
> ```elisp
> (require 'package)
> (add-to-list 'package-archives '("etaf" . "https://etaf.top/packages/") t)
> (setq emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
>       emacs-as-harness-model "your-model")
> (emacs-as-harness-load-extensions)
> ```
>
> Keep the last line even if you have no Extensions. It loads the harness before Emacs reopens your files, so that opening a file a model worked on can't start a program hidden beside it.
>
> Now open a file of a project and run `M-x emacs-as-harness-start-conversation`. [The page](https://trevoke.github.io/emacs-as-harness/#try) has the other commands, what to do if your server needs a key, and how to install with quelpa.
>
> For a later version, run `M-x package-refresh-contents`, then `M-x package-vc-upgrade` and give it `emacs-as-harness`. Conversations that are open go on.

## site/index.html

```html
<h2 id="try">Install it</h2>
<p>You need:</p>
<ul>
<li>Emacs 31.1 or later. We build and test it with 31.1, and it uses functions that older versions don't have.</li>
<li>Git.</li>
<li>Linux with bubblewrap (<code>bwrap</code>), for running commands and loading extensions.</li>
<li>A model that can call tools, on a server with an OpenAI-style chat completions API, on your machine or elsewhere.</li>
</ul>
<p>Emacs installs it from its repository. Evaluate this once, for example in <code>*scratch*</code>:</p>
<pre class="code" tabindex="0" aria-label="Emacs Lisp: install the harness"><code>(require 'package)
(add-to-list 'package-archives
             '("etaf" . "https://etaf.top/packages/") t)
(package-refresh-contents)
(package-vc-install "https://github.com/Trevoke/emacs-as-harness")</code></pre>
<p>The second form adds the package archive of <a href="https://github.com/emacs-taf/emacs-taf">ETAF</a>, which draws the list of conversations. Emacs installs ETAF too. You will see it compile, with a few warnings that do no harm.</p>
<p>Put this in your init file, with your server's address and model, and evaluate it or restart Emacs:</p>
<pre class="code" tabindex="0" aria-label="Emacs Lisp: init file"><code>(require 'package)
(add-to-list 'package-archives
             '("etaf" . "https://etaf.top/packages/") t)
(setq emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
      emacs-as-harness-model "your-model")
(emacs-as-harness-load-extensions)</code></pre>
<p>Keep the last line even if you have no extensions. It loads the harness before Emacs reopens your files, so that opening a file a model worked on can't start a program hidden beside it.</p>
<p>If your server needs a key, leave out the endpoint and model above, and list it as a provider. The key comes from a function, so it is never in the setting itself:</p>
<pre class="code" tabindex="0" aria-label="Emacs Lisp: a provider with a key"><code>(require 'auth-source)
(defun my-llm-key ()
  (auth-source-pick-first-password :host "api.example.org"))
(setq emacs-as-harness-providers
      '(("example" :endpoint "https://api.example.org/v1"
         :model "a-model" :key-function my-llm-key)))</code></pre>
<p>If Emacs says “Failed to install the following dependencies: etaf”, ETAF's archive was missing. Emacs has then fetched the harness, but does not turn it on. Evaluate the first block again as it stands here, and answer yes to “Overwrite previous checkout”.</p>
<p>For a later version, run <code>M-x package-refresh-contents</code>, then <code>M-x package-vc-upgrade</code>, and give it <code>emacs-as-harness</code>. Conversations that are open go on.</p>
<p>If you cloned the repository by hand before, take its <code>load-path</code> and <code>require</code> lines out of your init file.</p>
<h3 id="quelpa">With quelpa</h3>
<p>If you would rather use <a href="https://github.com/quelpa/quelpa">quelpa</a>, evaluate this in place of the first block. quelpa comes from the MELPA archive and needs <code>tar</code>. The first time, it also fetches MELPA's recipes, about 45 MB:</p>
<pre class="code" tabindex="0" aria-label="Emacs Lisp: install the harness with quelpa"><code>(require 'package)
(add-to-list 'package-archives
             '("etaf" . "https://etaf.top/packages/") t)
(add-to-list 'package-archives
             '("melpa" . "https://melpa.org/packages/") t)
(package-refresh-contents)
(package-install 'quelpa)
(quelpa '(emacs-as-harness
          :fetcher github :repo "Trevoke/emacs-as-harness"
          :files ("emacs-as-harness*.el" "extensions-guide.md")))</code></pre>
<p>For a later version, evaluate it again with <code>:upgrade t</code> before the last parenthesis. If quelpa says that <code>etaf</code> is unavailable, ETAF's archive was missing, and nothing was installed.</p>
<p>quelpa installs the harness's own files alone. Emacs's own way brings the whole repository, and loads nothing else of it.</p>
<h3 id="first">Your first conversation</h3>
```

## QA.org

```org
* Install it as a package [0/3]
:PROPERTIES:
:RECORDS: UC-113 ADR-31 ADR-32
:END:

This one is not done in the try-out copy. Make a new home folder, and start Emacs in it from a terminal:

: mkdir /full/path/to/a/new/home
: HOME=/full/path/to/a/new/home emacs

- [ ] ★ Do what the page says under "Install it", and nothing else → the list and a Conversation open. Was anything unclear?
- [ ] Close that Emacs, start it the same way, and run M-x emacs-as-harness-start-conversation at once → it asks for your message.
- [ ] Close it, run git reset --hard HEAD~1 in .emacs.d/elpa/emacs-as-harness of that home, and start it again. Ask for a long answer, and while it comes, install the later version as the page says → the answer comes to its end, and your next message is answered.

How it feels (1-5):

Feedback:

```

## For the record keeper

1. **Emacs's own way does not do what UC-113 says where something is missing.** Extensions 2a and 2b say that Emacs does not install the harness. quelpa does that. `package-vc-install` fetches it; without ETAF it does not turn it on, and in an older Emacs it turns it on all the same, and only says that `emacs` is missing. ADR-32, Consequences, says that a user of an older Emacs cannot install it. Recommended: say in 2a1, 2b1, and ADR-32 what each of the two ways does. The page above is true either way.
2. **The clone by hand** is no longer on the page as a third way, though epic-13.md has it. Emacs's own way makes a clone already. In its place a sentence tells those who followed the old page to take two lines out of their init file: with them left in, the old clone is loaded in place of the package. Recommended: leave it so.
