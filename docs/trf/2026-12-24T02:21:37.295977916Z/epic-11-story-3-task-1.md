---
carried-out: 59f6a02
---

The README, the site, and extensions-guide.md say what is so now that a Conversation can be about a Buffer in no Project, and what its model can see. Words alone change: no code, no test, and no record. This is the one task of user story 3, which **UL-20: Harness**, **UL-21: Workspace**, and **UL-22: Project** bring with them.

The new wording is given whole, so that the record keeper can read it before it is built.

## What was looked at first

Each sentence of the three was read against the standing records and the code at commit 84ddb15. Run in GNU Emacs 31.1, `emacs -Q --batch`:

- In a Conversation about a Buffer, list_buffers names every open Buffer. read_buffer refuses all but that one. describe_symbol gives the value of a user option, and not that of `kill-ring`. In one for a Project, read_buffer reads any Buffer, and describe_symbol gives `kill-ring`. In both the value of a variable named `my-api-key` is held back.
- An Extension's Tool under a name of its own is refused in a Conversation about a Buffer, also where it is enabled. One declared under the name read_buffer is called, with nil for :root and "/" as its default-directory.
- `(require 'emacs-as-harness-list)` alone loads all there is. Without ETAF it ends in an error, and `(require 'emacs-as-harness-views)` loads all but the list. `(require 'emacs-as-harness)` alone has no view.
- The site is plain HTML that no program builds. A push of `site/` publishes it. `site-src/check.mjs` checks it; only the lesson, `site/extend/index.html`, is built, and it is not touched.
- With the wording below in a copy of the repository, `site-src/check.mjs` ended in "all ok", each name in the guide was described by describe_symbol, and the two tests that read the guide passed. They compare it with the file itself, so no test holds its words.

## Steps

Each step replaces "Before" by "After", word for word; each "Before" is in its file once. None of the three files cites records, and none gets a citation: what each step reifies is named here.

1. `extensions-guide.md`, the line on a Tool's function. The end of the third point. The sentence before the new one shows where it goes. (**IO-150: The form that declares a Tool**, Each field: function; **BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule, "only read_buffer, list_buffers, describe_symbol, describe_key, apropos, read_library, and show_artifact are enabled in it".)

Before:

```
has to keep :root from the context itself.
```

After:

```
has to keep :root from the context itself. In a Conversation about a Buffer alone, :root is nil, default-directory is "/", and no Tool under a new name is offered.
```

2. `extensions-guide.md`, the names to read with describe_symbol. The docstrings say the rest, so the guide gives the names alone. (**IO-153: What an Extension can do with a Conversation**, Format, and Each field: directory, view, end, at, and from.)

Before:

```
emacs-as-harness-send-message, emacs-as-harness-open-artifact.
```

After:

```
emacs-as-harness-send-message, emacs-as-harness-stop-conversation, emacs-as-harness-answer-change, emacs-as-harness-undo, emacs-as-harness-open-artifact. For a view or a list of Conversations, also: emacs-as-harness-view-session-id, emacs-as-harness-view-end, emacs-as-harness-view-directory, emacs-as-harness-session-id-at-point-function, emacs-as-harness-start-from-function.
```

3. `README.md`, the first paragraph. The new sentence goes at its end. (**UL-22: Project**; **BR-101: A folder is taken for a Project where version control keeps it**, Rule; **UC-111: Ask about a Buffer**, Main success scenario step 1.)

Before:

```
once you have read the code and approved it.
```

After:

```
once you have read the code and approved it. A Conversation is for a Project, which is a folder under version control, or about a single Buffer that is in none.
```

4. `README.md`, a new section before "In this repository". This is the detail that the site leaves out. (**BR-100**, Rule; **BR-93: The model is told the names of the open Buffers with each message**, Rule; **BR-94: list_buffers names Emacs buffers and refuses undeclared operations**, Rule; **BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations**, Rule and Example 8; **BR-51: Nothing goes to another machine without the user's agreement**, Rule; **BR-17: User source state changes only by a change the user approved**, Rule; **ADR-18: Keep the harness's Tools out of password files and encrypted files**, Consequences; **ADR-17: Keep the harness's Tools out of minibuffers**, Decision; **UI-168: The command that starts a Conversation**.)

Before:

```
## In this repository
```

After:

```
## What the model can see

Whatever the model reads goes to the server you chose, and into the Conversation's transcript, an Org file, normally in `~/.emacs.d/emacs-as-harness/sessions/`. If the server is on another machine, you are asked before the first message goes there. You are not asked each time the model reads something.

What it can reach depends on where you run `M-x emacs-as-harness-start-conversation`:

| | In a Project | In a Buffer that is in no Project |
|---|---|---|
| It is told | the names of your open Buffers, of this Project or not, and the Project's `AGENTS.md` | the name of that Buffer |
| It can read | the Project's files, and any open Buffer | that Buffer |
| It can look up | the names of all open Buffers, the value of almost any variable, such as the text you last copied, what a key runs, and the documentation and source of your Emacs libraries | the same, but of the variables only user options and those with a value of their own in that Buffer |
| It can change | your Emacs, one change at a time, each only once you approve it | nothing |
| It can use Tools you add | yes | only one that replaces a built-in Tool it has there |

To have files edited, use `M-x emacs-as-harness-start-change` in a Git repository. The model then works in a worktree, and your own files change only when you merge.

Some things are held back: the text of `.gpg` files, of the files `auth-sources` names, and of the minibuffer; and the value of a variable whose name contains `password`, `passwd`, `passphrase`, `secret`, `token`, `api-key`, `api_key`, `apikey`, `credential` or `authinfo`. This goes by names, so it is not full protection. A password in another file, such as `.env`, in an ordinary Buffer, or in a variable with another name is read like any other text. Commands the model runs, and Tools you add, are not checked for any of this. A Tool you add runs without a question if it declares that it reads, or, in a Conversation that can edit, that it edits, whatever its function does.

## In this repository
```

5. `site/index.html`, "How you extend your running Emacs with an LLM", first sentence. A Conversation about a Buffer is offered no Tool that changes Emacs. (**BR-100**, Rule and Example 4.)

Before:

```
<p>In any conversation with a model, ask for something
```

After:

```
<p>In a conversation about a project, ask for something
```

6. `site/index.html`, "You can extend the harness the same way". The example under it stays as it is: its Tool is offered only where there is a :root. (**BR-100**, Rule; **IO-150**, Each field: function.)

Before:

```
and you can add your own:</p>
```

After:

```
and you can add your own for conversations about a project; one declared as reading or editing runs without a question, whatever its function does:</p>
```

7. `site/index.html`, the section on a workspace. The id "files" stays, and so does "One workspace" in the contents. (**UL-21: Workspace**, definition.)

Before:

```
<h2 id="files">A workspace: one conversation with its own files</h2>
<p>A workspace is a conversation with its own Git worktree. The model's edits, its commands and your review all belong to it.</p>
<p>You start one with <code>
```

After:

```
<h2 id="files">A conversation with a workspace of its own</h2>
<p>A conversation's workspace is the project it works on. Here that is a copy of its own, a Git worktree: the model's edits, its commands and your review all belong to it.</p>
<p>You start such a conversation with <code>
```

8. `site/index.html`, "Why inside Emacs", its last paragraph. It becomes a part with a heading and an id of its own, which step 11 links to. (**BR-51**, Rule; **BR-93**, Rule; **BR-94**, Rule; **BR-97**, Rule and Example 8; **BR-100**, Rule and Examples 2, 3, and 5; **BR-17**, Rule; **ADR-18**, Consequences.)

Before:

```
<p>Whatever the model reads is sent to the server you chose for it. If that server is another machine, you are asked before anything is sent there for the first time. The harness's own tools stay out of <code>.gpg</code> files and the files named in <code>auth-sources</code>. They don't recognise a password kept elsewhere, such as in <code>.env</code>.</p>
```

After:

```
<h3 id="see">What the model can see</h3>
<p>Whatever the model reads is sent to the server you chose for it. If that server is another machine, you are asked before the first message goes there. You aren't asked each time the model reads something. You are asked before each change the harness's own tools make to your Emacs.</p>
<ul>
<li>In a project, the model is told the names of your open buffers. It can read the project's files, any open buffer, and almost any variable, such as the one that holds the text you last copied.</li>
<li>In a buffer outside any project, the conversation is about that buffer alone. The model can't read your other buffers or your files. It can still look up the names of all your open buffers, your settings, and the source of your Emacs libraries.</li>
</ul>
<p>The harness holds some things back: <code>.gpg</code> files, the files named in <code>auth-sources</code>, and the value of a variable with a word such as <code>password</code>, <code>token</code> or <code>api-key</code> in its name. This is not full protection. A password kept anywhere else, such as in <code>.env</code> or in an ordinary buffer, is read like any other text.</p>
```

9. `site/index.html`, "What works and what is missing", the list. The new line goes before the last one. (**BR-100**, Rule; **UC-97: Fork a conversation with its files**, Extension 1a.)

Before:

```
<li>There is no package to install.</li>
```

After:

```
<li>A conversation outside a project sees one buffer. You can't add a second one, have it change your Emacs, or fork it.</li>
<li>There is no package to install.</li>
```

10. `site/index.html`, "Try it", the init file. One `require` is enough: the list loads the views, and the views load the core, the review, the fork, and the Artifacts. (**ADR-27: Show the list of Conversations and other panels with ETAF, apart from the core**, Consequences.)

Before:

```
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)
(require 'emacs-as-harness-list)      ; leave out without ETAF
(emacs-as-harness-load-extensions)    ; those you have approved
```

After:

```
(require 'emacs-as-harness-list)      ; without ETAF: 'emacs-as-harness-views
(emacs-as-harness-load-extensions)    ; those you have approved
```

11. `site/index.html`, "Try it", the warning. It stands before the commands. (**BR-51**, Rule; **BR-93**, Rule; **BR-97**, Rule.)

Before:

```
<p>Then open a file in a Git repository, preferably a clone, and run one of these:</p>
```

After:

```
<p>Know what you share before you send the first message. Whatever the model reads goes to your server, and you aren't asked each time. In a project it can read any open buffer, even your mail, and almost any variable. Close what it shouldn't see, and read <a href="#see">what the model can see</a>.</p>
<p>Then open a file in a Git repository, preferably a clone, and run one of these:</p>
```

12. `site/index.html`, "Try it", the command that starts a Conversation. (**UI-168**; **BR-100**, Rule.)

Before:

```
The model can't edit files here.</dd>
```

After:

```
The model can't edit files here. Run it in a buffer outside any project, and the conversation is about that buffer alone.</dd>
```

13. `site/index.html`, "Try it", the list. It shows the Conversations opened in the running Emacs, and not all there are. (**UI-178: The list of Conversations**.)

Before:

```
<dd>See all your conversations. 
```

After:

```
<dd>See the conversations open in this Emacs. 
```

14. `site/index.html`, "Try it", the command that resumes. (**UC-109: Resume a conversation**, Main success scenario step 1; **UI-181: The words that ask which Conversation to resume**.)

Before:

```
<dd>Go on with an earlier conversation, from any project.</dd>
```

After:

```
<dd>Go on with an earlier conversation, about any project or buffer.</dd>
```

15. Checks.
   - `git diff` shows the three files alone, and only what the steps name.
   - `node site-src/check.mjs site [a folder of your own]` ends in "all ok", with "/ -> /#see" among its lines. It needs Node.js 22 or later and Chrome. Look at the pictures it makes, narrow and wide, light and dark: the part "What the model can see", and "Try it".
   - The README, looked at as GitHub shows Markdown: the table has three columns in each row.
   - In a throwaway Emacs with a throwaway HOME, the init block of step 10 as it stands on the page, with its load-path led to the working copy: once with ETAF on the load path, and once without it and with the other name. Each loads without an error.
   - Each name in extensions-guide.md is described by describe_symbol in that Emacs.
   - `elk test-4x` once. The tests that read the guide are `emacs-as-harness-try-makes-a-project-and-commits-what-is-loaded` and `emacs-as-harness-try-has-an-extension-built-in-a-worktree`, and they need bubblewrap. No test is written.
   - Nothing is pushed: a push publishes the site, and that is the record keeper's to direct.

16. After the review. A review of the wording found nothing false, and asked for what a user would want to know besides. Each part replaces "Before", as the steps above left it, by "After". (**UL-22: Project**; **BR-101: A folder is taken for a Project where version control keeps it**, Rule; **BR-51: Nothing goes to another machine without the user's agreement**, Rule; **BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations**, Rule and Example 9; **BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule; **IO-150: The form that declares a Tool**, Format and Each field.)

`README.md`. Before:

```
If the server is on another machine, you are asked before the first message goes there. You are not asked each time the model reads something.
```

After:

```
If the server is on another machine, you are asked before the first message ever goes to its address. Once you agree, you are not asked again for that address, in later Conversations either, and you are not asked each time the model reads something. A proxy or tunnel that you reach on your own machine, such as at `localhost`, counts as your machine wherever it passes messages on, so you are not asked for it.

Each message takes with it all that was said and read in the Conversation before. Resume an earlier Conversation with another provider, with `C-u M-x emacs-as-harness-resume-conversation`, and all of that goes there.
```

`README.md`. Before:

```
What it can reach depends on where you run `M-x emacs-as-harness-start-conversation`:
```

After:

```
What it can reach depends on where you run `M-x emacs-as-harness-start-conversation`. A Buffer belongs to the Project its directory is in, which `M-x pwd` shows, whatever the Buffer holds: a mail Buffer you start with `C-x m` from a Project's file belongs to that Project. If your home folder is a Git repository, all in it that is in no other repository is one Project. When a Conversation is about one Buffer, you are asked for its first message with `User message about …`.
```

`README.md`. Before:

```
| It can use Tools you add | yes | only one that replaces a built-in Tool it has there |
```

After:

```
| It can use Tools you add | yes | only one that replaces a built-in Tool it has there |

A Conversation's own Buffer is named after the start of its first message, so the names of your Buffers tell the model how your other Conversations began.
```

`README.md`. Before:

```
`credential` or `authinfo`. This goes by names, so it is not full protection. A password in another file, such as `.env`, in an ordinary Buffer, or in a variable with another name is read like any other text.
```

After:

```
`credential` or `authinfo`; and Emacs's environment variables, such as `OPENAI_API_KEY`. This goes by names, so it is not full protection. A password in another file, such as `.env`, in an ordinary Buffer, or in a variable with another name is read like any other text, and so is a key that your init file copied from the environment into such a variable. In a Project, the same goes for the Project's `.git/config`, where a remote's address may hold a token, and for the files Git ignores. A Conversation about a Buffer has no Tool that reads a Project's files.
```

`site/index.html`. Before:

```
If that server is another machine, you are asked before the first message goes there. You aren't asked each time the model reads something. You are asked before each change the harness's own tools make to your Emacs.</p>
```

After:

```
If that server is another machine, you are asked before the first message goes to its address, and once you agree, not again, in later conversations either. You aren't asked each time the model reads something. You are asked before each change the harness's own tools make to your Emacs. Each message carries the earlier ones, with what the model read: resume a conversation with another provider, and it all goes there.</p>
```

`site/index.html`. Before:

```
your settings, and the source of your Emacs libraries.</li>
```

After:

```
your settings, and the source of your Emacs libraries. A buffer belongs to the project its directory is in (<code>M-x pwd</code>), so mail started from a project's file belongs to it, and a home folder under Git is a project too.</li>
```

`site/index.html`. Before:

```
<p>The harness holds some things back: <code>.gpg</code> files, the files named in <code>auth-sources</code>, and the value of a variable with a word such as <code>password</code>, <code>token</code> or <code>api-key</code> in its name. This is not full protection. A password kept anywhere else, such as in <code>.env</code> or in an ordinary buffer, is read like any other text.</p>
```

After:

```
<p>The harness holds some things back: <code>.gpg</code> files, the files named in <code>auth-sources</code>, Emacs's environment variables, such as <code>OPENAI_API_KEY</code>, and the value of a variable with a word such as <code>password</code>, <code>token</code> or <code>api-key</code> in its name. This is not full protection. A password kept anywhere else, such as in <code>.env</code>, in an ordinary buffer, or in a variable your init file copied a key into, is read like any other text. So, in a project, are <code>.git/config</code> and files Git ignores.</p>
```

`site/index.html`. Before:

```
aria-label="Emacs Lisp: init file"><code>(add-to-list 'load-path "~/src/emacs-as-harness")
```

After:

```
aria-label="Emacs Lisp: init file"><code>;;; -*- lexical-binding: t -*-
(add-to-list 'load-path "~/src/emacs-as-harness")
```

`site/index.html`. Before:

```
Run it in a buffer outside any project, and the conversation is about that buffer alone.</dd>
```

After:

```
Run it in a buffer whose directory is outside any project, and it asks for a “User message about …”: the conversation is about that buffer alone.</dd>
```

`site/index.html`. Before:

```
<p>With <kbd>C-u</kbd> before the first two you choose the provider.</p>
```

After:

```
<p>With <kbd>C-u</kbd> before starting or resuming a conversation you choose the provider.</p>
```

`extensions-guide.md`. Before:

```
- A Tool's function is called with the Conversation's directory as default-directory.
```

After:

```
- Declare a Tool so: (emacs-as-harness-define-tool "NAME" :description "..." :parameters '(("file" :type string :description "...")) :effect 'reads :function #'FUNCTION). NAME is letters, digits, and underscores; a type is string, integer, or boolean, and :optional t marks a parameter that may be left out. No model is offered the Tool until you add its name: (add-to-list 'emacs-as-harness-enabled-tools "NAME"). FUNCTION takes three arguments: a plist with :session-id and :root; a plist of the arguments given, each under its parameter's name, as :file; and a function to call once with (list 'result STRING) or (list 'error STRING). Your Tool is run where its effect is reads, or edits in a Conversation with a Worktree; runs and changes-emacs are refused.
- A Tool's function is called with the Conversation's directory as default-directory.
```

`extensions-guide.md`. Before:

```
In a Conversation about a Buffer alone, :root is nil, default-directory is "/", and no Tool under a new name is offered.
```

After:

```
In a Conversation about a Buffer alone, a Tool under a name of its own is never called; one that replaces a built-in Tool can be, with :root nil and "/" as default-directory.
```

## Known, and left

- The lesson begins "In any conversation with a model". It says that it shows the harness of 28 December 2026, when that was so. Its words change with its next trial, since each is read against its evidence again.
- The front page's promises, pictures, and captions stay. They show Conversations for a Project, and are true of those.
- A Project of Extensions that is there already keeps the guide it has: the harness writes one only where there is none. (**IO-97: Where the user's Extensions are kept**, Each field: guide.)
- The site and the README go on calling the program "the harness", which the site explains at its first use.
