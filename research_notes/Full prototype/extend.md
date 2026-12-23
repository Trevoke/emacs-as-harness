# Extension models: research notes

Date: 2026-12-23. Labels: **[src]** read in source; **[doc]** stated in the project's docs; **[inf]** my inference. Nothing was loaded or run.

Commits read:
- bb `12ebafd436d09bcdb1e5c3643d3ae234ddcde06a`
- LispM `6672575f59dd6b9d001d11cba67ce4089f5b5b29`
- gptel `8be3336b62cbe741de2125c76c757b17c641a3c7`
- claude-code-ide.el (ccide) `3e742ae7da47ef61091cc45d0f9e11172c376431`
- agentskills `83021e2be457a9b6679148719c1f6074f0ad975e`
- ETAF `bbcfcb05361eddf84f5697ba42a2d918890f64c8`

Clones are in `/tmp/claude-1000/s/346669309136/scratchpad/research/extend/`; ETAF is in `/tmp/claude-1000/s/346669309136/scratchpad/etaf-src/emacs-taf`.
In paths below, `BBREF` = `bb/plugins/bb-guide/skills/bb-plugin-authoring/references`.

## 1. Per system

### bb
- Unit: a TypeScript package. The manifest is `package.json` with a `bb` block: server, app, host, skills, themes, name, description, branding. [doc] `BBREF/quickstart.md:30-69`
- Extensible: settings, storage, CLI commands, RPC, HTTP routes, agent tools, instructions, skills, lifecycle events, one dispatch checkpoint, schedules/services, providers, environments, machines, UI slots. [doc] `BBREF/backend-foundation.md:26-36`, `SKILL.md:77-127`
- Load: a factory `plugin(bb)` runs at load/reload/enable, time-boxed to 30 s. A throwing reload leaves the previous registrations running. [doc] `BBREF/backend-foundation.md:21-24`
- Cleanup: `bb.onDispose`, LIFO; a stale `bb` object throws. [doc] `BBREF/backend-ui-lifecycle.md:115-141`
- Discover: local path, npm, git, marketplace. [doc] `BBREF/distribution.md:91-107`
- Off: `bb plugin enable|disable <id>`. [doc] `bb/packages/templates/src/templates/bb-guide-plugins.md:73`. Disabling a provider plugin leaves open threads in a provider-unavailable state. [doc] `bb/docs/provider-plugin-api.md` Rules, after section 1
- Version: package version plus `engines.bb` and `engines.bbPluginSdk` ranges. [doc] `BBREF/quickstart.md:126-134`. New API carries an `experimental_` prefix. [doc] `SKILL.md:29-32`
- Tool names are unique across plugins; the earlier plugin wins. [doc] `BBREF/backend-cli-agents.md:214-218`
- Smallest tool, real code: `bb/examples/plugins/echo-provider/server.ts:24-30` [src]

      bb.agents.registerTool({
        name: ECHO_STAMP_TOOL_NAME,
        description: "Stamp a piece of text with the echo provider's seal.",
        parameters: echoStampToolParametersSchema,
        presentation: ECHO_STAMP_TOOL_PRESENTATION,
        execute: ({ text }) => `stamped: ${text}`,
      });

- Smallest prompt extension: `bb.agents.contributeInstructions(() => text || null)`, `bb/plugins/custom-instructions/server.ts:50-52` [src]
- Provider plugin: same file `:32-` registers id, name, icon, capabilities, models. The plugin also owns a bridge process that translates the agent's output into bb's vocabulary. Principles: zero first-party privilege; each fact in one place; core understands a small vocabulary; every client renders without plugin code. [doc] `bb/docs/provider-plugin-api.md`, "Principles" and "Layers"
- "Builds itself": bundled skills (`bb-cli`, `bb-plugin-authoring`, `publish-a-plugin`, `skill-creator`) teach an agent to scaffold, build, install and reload a plugin. [src] `bb/plugins/bb-guide/skills/`. The authors say users add features "by just asking it", and that workflows, ask-user-question, side chat, crons, previews and remote access are plugins. [doc] `bb/apps/web/src/blog/posts/an-agentic-ide-that-builds-itself.md:33-47`
- Events announce and cannot block or veto; hooks ask. The `message.dispatch` hook answers proceed, wait or reject, never rewrites, and the user's Send now skips it. [doc] `BBREF/backend-events.md:27-30`, `:130-` (section `bb.experimental_hooks`)

### ETAF: etaf-ext
- Extends views only: decorations, companion views, overrides, one overlay, popup, badge, commands, keys, per-extension storage. [src] `core/packages/etaf-ext/lisp/etaf-ext-core.el:231-323`
- Declared by `etaf-ext-define` / `etaf-ext-register`; unknown keys and unknown permissions signal an error. [src] same file `:117-124`, `:258-265`, `:325`
- Discovered by `require`; extensions are ordinary Emacs packages. [doc] `etaf-ext/README.md` Quick Start
- Off: per extension, per app allow/deny, per page Pure Mode; three consecutive errors suspend it. [src] `etaf-ext-store.el:236-267`, `etaf-ext-runtime.el:149-193`, `:1060`
- `:version` is a display string; I found no compatibility check in registration. [src] `etaf-ext-core.el:266-323`
- Smallest real example: `core/packages/etaf-hints/etaf-hints.el:151-168` [src]; shortened:

      (etaf-ext-define etaf-hints
        :activation 'on-command
        :permissions '(keys notify)
        :commands '((jump :subkey "f" :label "..." :fn etaf-hints--cmd-jump)))

### ETAF: etaf-app-register
- A manifest registry for whole apps: title, feature, category, hosts, open, session, window, panel, capabilities, doctor. [src] `core/packages/etaf/lisp/etaf-app.el:303-312`, `:471`
- Function fields accept unloaded symbols, so an autoload registers the app and `:feature` loads on launch. [doc] `core/packages/etaf-manual/book/en/applications.md:114`
- Off: `etaf-app-unregister` (`etaf-app.el:481`). No version key in the valid keys. [src] `:310-312`
- Smallest example: `apps/etaf-pomodoro/etaf-pomodoro.el:159-174` [src]; `:title`, `:open`, `:hosts`, `:session (:create :view :close)`.
- `:capabilities` is validated as symbols and stored. In etaf-desktop, demo values are window traits such as `resizable`, not permissions (`apps/etaf-desktop/examples/etaf-desktop-demo.el:380-396`). [src]

### LispM
- Tools: `lispm-deftool`, parameter list compiled to JSON Schema. `:permission` class defaults to `read`; also `:async`, `:preview`, `:targets`, `:deferred`, `:always-ask`. [src] `lisp/lispm-tool-core.el:141-263`. Registering a name again silently replaces the tool. [src] `:115-118`
- Roles: `lispm-defrole` or an Org file in `lispm-role-directories`. Standing agents: `lispm-defagent`. [src] `lisp/lispm-core.el:429`, `:564`; [doc] `DESIGN.org:95-107`
- Smallest role: `(lispm-defrole assistant "A general assistant for whatever the user is doing in Emacs.")` [src] `lisp/lispm.el:163`
- Hooks: abnormal hooks for system prompt, request context, tool call, response, turn end, session end. [src] `lisp/lispm-util.el:72-136`
- Hook to agent: `lispm-watch AGENT HOOK :when :prompt`, `lispm-every`. [src] `lisp/lispm-conditions.el:683`, `:716`
- Memory: Org files per project and per role, reached through tools (`remember`, `recall`, `forget`). It is data, not a code extension point. [doc] `DESIGN.org:434-463`
- Providers: `lispm-backends` is a `defcustom` alist: `:api` shape, `:url`, `:model`, `:key`, `:features`. [src] `lisp/lispm-core.el:52-`. A new wire shape is one entry in `lispm-api-shapes` [doc] `DESIGN.org:913-920`, but that is a `defconst`, so it is an edit to the source and not a user extension point [src] `lisp/lispm-api.el:64`.
- Skills: an Org file with `#+title`, `#+description`, text, and `:lispm load` source blocks; found by `search_tools`, loaded by `skill`. [doc] `DESIGN.org:1056-1089`; example `skills/worktree.org:1-2`
- MCP: `lispm-mcp-servers`; server tools become `mcp__SERVER__TOOL`, class `mcp`, asks by default, deferred. [src] `lisp/lispm-mcp.el:62-76`; [doc] `DESIGN.org:969-991`

### gptel
- Tools: `gptel-make-tool`. Registry `gptel--known-tools` is separate from the active list `gptel-tools`. [src] `gptel-request.el:1521`, `:1584`, `:1632`. Bundles no tools. [doc] `README.org:1446`
- Per tool: `:async`, `:confirm` (boolean or predicate), `:include`, `:category`. [src] `gptel-request.el:1529-1552`
- Smallest example: README `read_buffer`, `README.org:1457-1469` [doc]
- Hooks: `gptel-pre-tool-call-functions` can stop, block, change args, supply a result, or set `:confirm`, which overrides every other confirmation setting. [src] `gptel.el:266-307`
- That hook runs under `with-demoted-errors`, so a failing hook does not hold back the call. [src] `gptel.el:1539`
- Providers: constructors such as `gptel-make-openai`; other wire formats are `cl-defgeneric` methods on the backend. [src] `gptel-openai.el:735`, `gptel-request.el:1721`, `:2656`, `:2786`
- Presets: `gptel-make-preset`, a named bundle of settings. [src] `gptel.el:2718`
- MCP: `gptel-mcp-connect` applies `gptel-make-tool` to each server tool. [src] `gptel-integrations.el:111`, `:181`

### claude-code-ide.el
- `claude-code-ide-make-tool` with `:function :name :description :args`; served to the Claude CLI over HTTP MCP. [src] `claude-code-ide-mcp-server.el:101-152`
- Example: `project-info`, `claude-code-ide-emacs-tools.el:416-420` [src]
- Off: `claude-code-ide-enable-mcp-server`, default nil. [src] `claude-code-ide-mcp-server.el:52`
- Registration uses `add-to-list` on the whole spec, so a changed spec with the same name is added beside the old one. [src] `:150`; consequence [inf]
- Conversation context comes from a dynamically bound session id and a macro. [src] `:95`; [doc] `README.org:573-599`
- `claude-code-ide-mcp-allowed-tools` defaults to `auto`: every registered tool is passed to `--allowedTools`. [src] `claude-code-ide.el:148-158`, `:1236-1246`. `executeCode` (Elisp evaluation) defaults to on. [src] `:203`

### Agent Skills
- A directory with `SKILL.md`; `name` and `description` required. Metadata at startup, body on activation, files on demand. [doc] `agentskills/docs/specification.mdx:8-42`, `:216-224`
- Version is only a `metadata` convention; `allowed-tools` is experimental. [doc] `:44-55`, `:163-167`
- Clients are advised to gate project-level skills on a trust check. [doc] `agentskills/docs/client-implementation/adding-skills-support.mdx:89-91`

### AGENTS.md
- Plain Markdown, no required fields; the nearest file wins; the user's prompt overrides it; agents will try to run checks it lists. [doc] https://agents.md/

### MCP
- `tools/list` returns name, description, inputSchema; `tools/call` runs one; `listChanged` announces changes. A human SHOULD be able to deny calls; tool annotations MUST be treated as untrusted unless the server is trusted. [doc] https://modelcontextprotocol.io/specification/2025-06-18/server/tools (the 2025-06-18 revision; I did not check for a newer one)

## 2. What the core keeps
- bb: assembling deltas, events, persistence and timeline projection. A plugin's hook decides but never rewrites. [doc] `provider-plugin-api.md` Layers; `BBREF/backend-events.md` hook section
- etaf-ext: the application alone owns the Host tree; extensions get detached snapshots and write only their own slot. [doc] `etaf-ext/docs/architecture.md`, invariant 1
- LispM: approval, transcript and turns. Outside checks can tighten a decision, never relax it; an erroring check asks. [src] `lisp/lispm-tool-permissions.el:172-226`
- gptel: little is reserved; a hook can relax confirmation. [src] `gptel.el:295-302`

## 3. Trust
| System | Runs as | Declared permissions | Enforced? | Model can add one? | Who approves |
|---|---|---|---|---|---|
| bb | full trust, in the server, can read other plugins' secrets | none found | no | yes, through the CLI and skills | y/N prompt; no TTY refuses unless `--yes` |
| etaf-ext | plain Elisp in Emacs | `:permissions` | on the context API only | not addressed | not addressed |
| LispM | plain Elisp in Emacs | tool class | yes, before each call; not inside the function | yes, `write_skill`, always asks | the user, on a diff |
| gptel | plain Elisp | `:confirm` | before the call | only if given such a tool [inf] | the user's init file |
| ccide | plain Elisp | none | no, auto-allowed by default | possible through `executeCode` [inf] | Claude CLI settings |

Sources: bb `apps/cli/src/commands/plugin.ts:561-576` and the install action near `:1405-1417` [src], `BBREF/distribution.md:104-107` [doc]. etaf-ext `lisp/etaf-ext-runtime.el:226-241` [src]; ordinary Elisp can call other functions directly, so this is discipline, not a sandbox [inf]. LispM `lisp/lispm-skills.el:150-152` [src]; project skills pinned by sha256, `lisp/lispm-skills-core.el:59`, `:469-507` [src]; "Unrestricted code is outside the permission model", `DESIGN.org:530-535` [doc].
- bb's prompt is in the CLI. An agent that can run the CLI can pass `--yes`. The docs tell it to do so only after the user confirms. [src]+[doc]; that this is instruction and not enforcement is [inf], and I did not trace the server route's checks.

## 4. Emacs mechanisms
- Free: package install, versions, dependencies, activation, pinning, `package-load-list` to disable, `package-review-policy` to read code first. [doc] https://www.gnu.org/software/emacs/manual/html_node/emacs/Package-Installation.html
- Free: `defcustom` types and saving; hooks; `cl-defgeneric` dispatch; autoloads; `use-package` configuration. [inf, common knowledge]
- Not enough [inf]:
  - no owner recorded for a registration, so unloading a package does not reliably remove its tools;
  - hooks have no error isolation unless the caller adds it;
  - no per-conversation or per-project choice of what is active;
  - no contract version between harness and extension beyond Package-Requires;
  - no privilege boundary at all;
  - a synchronous function blocks every conversation, since they share one Emacs.

## 5. What is used in practice
Method: grep over non-test source; approximate, because some plugins use the newer Context API and aliases.
- bb bundled plugins, 54 directories: 47 have `app.tsx`, 42 `server.ts`, 34 a `skills/` directory. Dotted API use: `bb.rpc` 26, `bb.sdk` 26, `bb.storage` 22, `bb.cli` 21, `bb.settings` 9, `bb.events` 9, `bb.agents` 7. `agents.registerTool` appears in 2 (workflows, mcp-gateway), and ask-user-question registers one through the newer `ctx.agents.tool` (`plugins/ask-user-question/src/server.ts:74`), so at least 3. The dispatch checkpoint is used by concurrency-limit and drafts. UI, CLI and skills dominate; native tools are rare. [src]
- bb marketplace page: categories are mostly views, thread management, usage meters, notifications, themes, with some providers and memory. The excerpt was truncated (57 plugins seen) and its numbers are unlabelled. [doc] https://getbb.app/marketplace
- bb wraps agents that bring their own tools, which probably explains the few tools; this harness runs its own loop. [inf]
- gptel: the README lists 7 third-party collections, all tools. [doc] `README.org:1518-1531`. The wiki's are filesystem, command, Emacs, web, SQL, edit. [doc] https://github.com/karthink/gptel/wiki/Tools-collection
- LispM: 55 `lispm-deftool` forms in `lisp/` and `skills/`; 2 `lispm-defrole`; 3 bundled skills. Most-attached internal hooks: session end, state change, system prompt, turn end, tool call. [src]
- ETAF: 24 non-test `etaf-app-register` calls against 4 `etaf-ext-define` extensions. [src]

## 6. Recommendation [inf]
An extension is an ordinary Emacs package or init-file code. No manifest, no plugin manager. Three code points and one text point. The harness's own six Tools and its default provider use the same functions.

### 6.1 Tool
    (emacs-as-harness-define-tool "list_todos"
      :description "List TODO lines in the conversation's project."
      :parameters '((:name "target" :type string :description "Directory"))
      :effect 'read
      :async t
      :function #'my-list-todos)   ; (CONTEXT ARGS DONE)
- CONTEXT is a plist: conversation id, project root.
- `:effect` is required, with no default. The first release admits only `read`.
- Duplicate names signal an error unless `:replace t`.
- A separate `defcustom`, `emacs-as-harness-enabled-tools`, turns Tools on; defining one does not offer it to a model.
- The core validates arguments, catches errors, bounds output, records the call, and decides on approval.

### 6.2 Provider, as data
    (defcustom emacs-as-harness-providers
      '((local :url "http://127.0.0.1:8080/v1" :model "example-model" :key nil)) ...)
- `:key` is nil or a function, never a string in the file.
- No generics until a second wire shape is wanted; then `cl-defgeneric` on the shape.

### 6.3 Events, announce only
    (add-hook 'emacs-as-harness-event-functions
              (lambda (event) (pcase (plist-get event :type) ('turn-ended ...))))
- Types: conversation-created, state-changed, message-added, tool-started, tool-finished, turn-ended, turn-failed.
- Each function is called in its own error handler; return values are ignored; it gets ids and copies.
- Views need no point of their own: an ETAF view reads core functions, listens to events, calls commands, and may call `etaf-app-register`. The core never requires ETAF.

### 6.4 Text
- The project's `AGENTS.md`, nearest file first, added when a conversation starts and noted in its transcript.

### Left out for now
Skills with code, MCP, roles/presets, workflows, a marketplace, hot reload, permission lists on extensions, hooks that alter messages, and Tools written by a model. MCP and skills can later produce ordinary Tool declarations. When write Tools arrive, add a check hook that can only tighten a decision and asks on error (LispM's rule, not gptel's).

### Questions only the user can answer
1. Who writes extensions: only the user, or other people too?
2. May a model propose an extension, and does approving it mean this call, this session, or for good?
3. Is the first thing to extend a Tool, a view, or a text instruction?
4. Is a project's own text (AGENTS.md, later skills) trusted on sight, or only after the user marks the project trusted?

## Not established
- What the marketplace numbers count, and the full plugin list.
- Whether bb's server refuses an unconfirmed install made without the CLI.
- How much third parties extend LispM, ETAF or ccide; I saw only bundled extensions.
- None of the behaviour above was tested by running it.
