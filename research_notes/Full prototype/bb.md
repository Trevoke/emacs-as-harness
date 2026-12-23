# bb: thread forking and worktree lifecycle — research notes

Source: https://github.com/get-bb/bb at commit 12ebafd436d09bcdb1e5c3643d3ae234ddcde06a (2026-12-22), cloned to
/tmp/claude-1000/s/346669309136/scratchpad/research/bb/repo . Nothing was run. Issues read 2026-12-23 through a page-summarising fetcher, search lists only partly.
Marks: [S] read in source, [D] stated in docs/changelog, [I] my inference, [ISSUE] reported in an issue, not verified by me.

Path short forms:
- T/  = apps/server/src/services/threads/
- E/  = apps/server/src/services/environments/
- W/  = plugins/environment-git-worktree/
- G/  = packages/templates/src/templates/

## 1. Fork

### Preconditions
- [S] Source must exist, not be deleted, not be archived. T/thread-fork.ts:15-31
- [S] Provider must support fork. T/thread-fork.ts:33-44
- [S] Source must have a `ready` environment with a path. T/thread-fork.ts:46-62
- [S] Fork must stay on the source's host. T/thread-create.ts:189-221. [D] Reason: the provider session lives there. G/bb-guide-threads.md:189-190
- [S] No provider session to clone -> error `fork_source_session_unavailable`. T/thread-create.ts:951-957

### Two copies are made
1. Provider session: cloned by the provider's bridge.
   - [S] Claude Code: SDK forkSession over the transcript file, optional upToMessageId; new file in the same project dir. plugins/provider-claude-code/src/bridge/session-fork.ts:86-125; bridge.ts:2967-3010
   - [S] Codex: `thread/fork`, optional lastTurnId. plugins/provider-codex/src/bridge/bridge.ts:1541-1556
   - [S] Pi: session file copied, optional checkpoint id. plugins/provider-pi/src/bridge/bridge.ts:898-949
   - [S] ACP: `session/fork`, tip only. packages/provider-bridge-acp/src/bridge/bridge.ts:2885-2897, 4646-4654
2. bb's own event history, copied row by row to the new thread, with providerThreadId set to null. T/thread-fork-history.ts:348-415

### What the copied history holds
- [S] Only these event types: client/turn/requested, turn/started, turn/input/accepted, item/completed, item/backgroundTask/completed, turn/completed, thread/compacted, system/manager/user_message. T/thread-fork-history.ts:251-260
- [S] The code comment states the exclusions: identity, provisioning, usage snapshots, operations, streaming deltas, and "pending-interaction and goal state that belongs to the source thread alone". :244-250
- [S] Rows of a turn are kept only if that turn has a turn/completed event; a user request is kept only if it was accepted. :305-338
- [I] Tool calls and results come across as item/completed (complete items only).
- [S] Hidden forks do NOT get the event history, only the provider session: historyEndSequence is null unless visibility is "visible". T/thread-create.ts:559-564; test "keeps a hidden fork's timeline free of inherited history", apps/server/test/public/public-thread-fork.test.ts:1844
- [S] Attachment ownership is copied. packages/db/src/data/threads.ts:421-430
- [I] Queued messages are not copied: the fork path copies events and attachment ownership only; I saw no queue copy.

### Settings
- [S] Copied: permission mode (request may override), model, reasoning level, service tier, project, provider. T/thread-fork.ts:103-115
- [S] Section and pin copied only for visible forks. T/thread-fork.ts:116-121
- [S] Session options: not in the fork request schema or in the forwarded request. packages/server-contract/src/api/threads.ts:239-253, T/thread-fork.ts:86-132

### Title
- [S] Visible fork, no title given, no visible first prompt: "(1) foo", then "(2) foo" for a fork of "(1) foo". T/title-generation.ts:120-134; T/thread-create.ts:854-865
- [I] Two forks of the same "foo" are both "(1) foo": the number comes from the source title, not a count of forks.
- [D] With a first prompt, title is generated from the prompt. G/bb-guide-threads.md:195

### Fork points
- [S] `sourceSeqEnd` is an event number. bb finds the last root turn started at or before it and cuts at that turn's END, so forks land only on turn boundaries. T/thread-fork-history.ts:97-173
- [S] That turn not completed -> `fork_source_turn_incomplete`. :114-118
- [S] No turn at or before it -> refused. :105-109
- [S] Provider without rewind: only the latest turn. :141-157. `supportsSessionRewind` = (fork === "checkpoint"). apps/server/src/services/providers/plugin-provider-registration.ts:204
- [S] Checkpoint provider but no checkpoint recorded for that turn -> refused. :163-167
- [D] An anchor on a user message branches before it. G/bb-guide-threads.md:180-183. [I] Consistent with source: the request precedes its turn/started.
- [S] Declared values: Claude Code, Codex, Pi "checkpoint"; ACP default "none", some known agents "tip". plugins/provider-claude-code/server.ts:90, provider-codex/server.ts:46, provider-pi/src/declaration.ts:20, provider-acp/src/declaration.ts:14-24, provider-acp/src/known-agents.ts
- [S] UI: action "Fork into new thread" on assistant messages only; passes sourceSeqEnd, no environment choice. apps/app/src/core-contributions/message-actions.ts:182-216

### Turn still running
- [S] No sourceSeqEnd: visible history ends at the last completed turn. T/thread-fork-history.ts:205-212. For checkpoint providers the clone is also pinned to that turn's checkpoint, if one is usable. :219-241
- [S] Tip-only provider, or no usable checkpoint: descriptor has no checkpoint, so the provider clones whatever its session holds. :213-218, :241
- [I] In that case the model's context may include part of the running turn that the shown history omits.

### Source thread
- [I] Not stopped or changed: no write to the source row or events in the fork path.
- [S] Existing links are ids only: child stores sourceThreadId and originKind "fork"; parentThreadId is forced null for forks. packages/db/src/data/threads.ts:403-409. So "fork of" and "child of" are separate relations.
- [S] Source row deleted -> link set null. packages/db/src/schema.ts:756-759
- [S] Archiving a source also archives its HIDDEN forks and its children, not visible forks. T/thread-archive.ts:221-229
- [S] Optional lifecycleOwnerThreadId ties archive/delete to an owner. schema.ts:752-755; G/bb-guide-threads.md:225-232

### Display
- [S] Child: "Forked from <title>" link above the composer and in the info card; hidden if source is archived or in another project. apps/app/src/core-contributions/parent-thread.tsx:31-77
- [S] Source: "Forks" section in Info listing visible forks. apps/app/src/core-contributions/components/ThreadInfoEntries.tsx:254-264

### Starting and crash safety
- [S] Idle fork (no prompt) allowed; records an empty provider session, then goes idle. T/lifecycle/machine.ts:562-572; T/lifecycle/run.ts:202-210
- [S] Copy runs in small slices; the thread carries a "copying" mark; sends are refused meanwhile (409 fork_history_copying). T/thread-fork-history.ts:341-407; T/dispatch-attempt.ts:394-402
- [S] A half-copied fork is deleted at next boot. T/thread-create.ts:369-380; test thread-fork-history.test.ts:218

### Related but different
- [D] edit-message: same thread; replaces the chosen turn and all later ones; keeps folder changes. G/bb-guide-threads.md:197-223
- [D] clear: same thread, environment, history, settings; fresh model context. G/bb-guide-thread-lifecycle.md:24-32
- [S/D] Side chat: a hidden fork sharing the workspace; can send a reply back to the source. plugins/side-chat/PLUGIN_OVERVIEW.md, plugins/side-chat/server.ts:109-142

## 2. Files a fork sees
- [S] Default: the SAME directory. environment defaults to {type:"reuse", source environment}. T/thread-fork.ts:90-93. So uncommitted changes are visible, and shared both ways from then on [I].
- [S] New worktree: cut from the requested base, or the project default base. NOT from the source thread's branch, commit or dirty tree. T/thread-environment-placement.ts:538-551; W/server.ts:292-299 (sourcePath = projectCheckout.path); W/host/base-branch.ts
- [S] .worktreeinclude files come from the project checkout too, not the source thread's worktree. Same sourcePath; W/host/worktree.ts:546-551
- [I] To carry on from the source's commits, name its branch as --base-branch. Uncommitted changes are never carried into a new worktree; I found no stash, patch or snapshot step.
- [I] Forking at an earlier message does not rewind files: no file step anywhere in the fork path. So an old-point fork reads an old conversation over current files.
- [S] After an in-thread directory move, bb tells the agent its new path (G/system-message-environment-directory-updated.md). I found no equivalent for a fork into a new worktree.

## 3. Worktree life

### Location and names
- [S/D] <data dir>/plugins/environment-git-worktree/host-data/worktrees/<path key>/<repo name>; docs show the key as a thread id. docs/worktrees.md:24-26; W/host/paths.ts:84-112
- [S] Branch: <prefix><title slug>-<thread id>, prefix default "bb/", configurable. T/thread-create-helpers.ts:32-40; packages/domain/src/app-settings.ts:7,86
- [S] Created detached at the base; branch named when the title is ready, alongside setup. E/environment-creation.ts:453-465; W/host/worktree.ts:705-706, 760-798; docs/worktrees.md:118-121
- [ISSUE] No custom branch name yet: #10284 (open).

### Base
- [D] Bare name: origin/<name> when local is equal or behind, local when ahead or diverged; explicit refs exact. docs/worktrees.md:48-51; W/README.md
- [S] Fetches first, 60 s limit; if bb itself chose origin/<name> and the fetch fails, uses the last fetched ref and says so. W/host/worktree.ts:71, 288-425; W/host/base-branch.ts
- [S] New branches have no upstream (--no-track). W/host/worktree.ts:707-715
- [S] Refuses non-git folders and repos with no commits. :629-644

### Ignored files
- [S] .worktreeinclude, gitignore syntax, read from the source checkout. Copies only; never overwrites; skips symlinks; blocks paths escaping the worktree; failures are reported, not fatal. W/host/worktree-include.ts:100-154 (file-local lines); docs/worktrees.md:58-90

### Hooks
- [D] .bb-env-setup.sh: tracked file, cwd = worktree, stdin closed, output in transcript, 15 min. Runs only in paths bb created. G/bb-guide-environments.md:26-62
- [S] 15 min constant: E/environment-hook-timeout.ts:1
- [D] Setup failure, timeout or cancel -> thread does not start, worktree removed. docs/worktrees.md:124-125; G/bb-guide-environments.md:56-59
- [S] Git-level create failure removes the worktree and the owned branch. W/host/worktree.ts:744-757, 567-584
- [S] Unknown hook outcome (daemon restart) blocks automatic cleanup. E/environment-hooks.ts:222-225
- [S] Teardown failure is logged; removal goes on. E/environment-hooks.ts:193-204
- [S] A leftover worktree from an earlier attempt holding the branch is removed only if clean. W/host/worktree.ts:163-205

### Warm pool
- [D] Opt-in, 0-4 per checkout; default base only; checked against the remote at handoff, fast-forwarded and set up again if behind; replaced after 8 h. docs/worktrees.md:130-170; W/README.md

### Sharing
- [D] Several threads may share one environment. G/bb-guide-environments.md:10-11
- [I] No edit lock between threads found. The guard found is about preparing a path or switching branch: "Cannot checkout branch while another thread is using this checkout". E/path-admission.ts:16-17, 132-138
- [D] Child threads get a fresh worktree by default (W/README.md); forks get the shared one.
- [S] Adopted (user-made) worktrees: ownsPath false; never removed by bb. W/server.ts:257-279; W/README.md

### Status
- [S] Environment status: creating, provisioning, ready, error, destroyed. packages/domain/src/environment.ts:56-62
- [S] Separate lifecycle phase: active, retiring, teardown, destroyed; teardown running/failed/removed, attempt, needsRecovery. :130-141
- [S] Thread status: pending, idle, starting, active, stopping, error. docs/lifecycle-diagrams.md

## 4. Cleanup
- [S] An environment is held by any thread neither archived nor deleted, or still active/stopping. packages/db/src/data/threads.ts:81-89, packages/db/src/data/environments.ts:349-351
- [S] Last one archived -> grace, default 300,000 ms. packages/plugin-sdk/src/internal/host-policy.ts:2942,2949; E/environment-engine.ts:1718-1744
- [D] Last one deleted -> at once. docs/worktrees.md:177
- [D] Order: teardown script, kill processes, git worktree remove --force, delete branch if safe. docs/worktrees.md:184-202
- [S] Processes with cwd inside: SIGTERM, 2 s, SIGKILL. packages/process-utils/src/cwd-processes.ts:177-207. Includes the user's own shells [D] docs/worktrees.md:184-189
- [S] NO uncommitted-changes check in removeWorktree. The checks are worktree-local refs (refs/worktree, bisect, rewritten) and unfinished merge/rebase/cherry-pick/revert/bisect. W/host/worktree.ts:817-919
- [D] Uncommitted changes in a removed folder are not recoverable. G/bb-guide-thread-lifecycle.md:162-163
- [S] The archive dialog opens only for threads with children. apps/app/src/components/thread/ThreadActionsProvider.tsx:604-610
- [ISSUE] #5952 (open) asks for a warning before archiving with uncommitted work.
- [S] Branch deleted only if bb owns it, no other worktree has it, and its commits are on a remote, a tag, or the base, or were squash-merged. Compare-and-delete with update-ref -d <ref> <oid>. W/host/worktree.ts:1069-1216
- [S] Kept branches are marked branch.<name>.bbOwned in git config. :921-944
- [D] Failure retries after 1, 2, 4, 8 min, then "Needs recovery" and a manual command. G/bb-guide-environments.md:191-209
- [D] Restore recreates the worktree on its branch. G/bb-guide-thread-lifecycle.md:149-163

## 5. Getting work back
- [S] bb shows status, diffs (uncommitted, branch, all, per commit), Viewed marks. plugins/git/skills/git/SKILL.md
- [S] Commit: `git add -A` + commit with a generated message. packages/host-workspace/src/host-workspace.ts:153-161; apps/server/src/routes/environments.ts:253-312. Button off by default. plugins/git/skills/git/SKILL.md
- [S] PR: finds the branch's PR, shows checks/review/mergeability, marks ready/draft, merges by `gh pr merge --merge|--squash|--rebase`. plugins/github-pr-status/host/git-host.ts:313-330; its SKILL.md
- [I] Not found: local merge into base, PR creation, push, conflict resolution. Left to the agent or user with git/gh. Conflicts are only reported as PR state. (Searched the git and PR plugins, server and host packages; not an exhaustive proof.)

## 6. Words
- [D] G/bb-guide-overview.md:10-19: Project maps to a repository. Thread: a single agent conversation. Environment: where a thread runs. Machine: execution host. Provider: agent backend. Terminal: persistent PTY.
- [D] CHANGELOG.md:51: "workspace" was overloaded, so UI/CLI/docs now say folder (the agent's directory), environment (its lifecycle), checkout (a git working copy). API identifiers unchanged.
- [S] host = machine in API names (hostId).
- [S] Holder: user, plugin:<id> or thread:<id>; keeps an environment alive. packages/domain/src/environment.ts:5-10
- [S] Parent = coordinates a child and hears its outcome; source = where a fork came from; lifecycle owner = archives/deletes with it.
- [S] Section: sidebar group. Visibility: visible or hidden.

## 7. Pitfalls
- [ISSUE] #1500 (closed): first version cloned only the provider session, so forks had blank timelines. Now the history is copied.
- [ISSUE] #5952 (open), #6824 (closed; private refs and clean merge state lost on removal, now guarded).
- [ISSUE] #10216 (open): idle live threads' worktrees vanished on Windows while environments still read "ready"; cause unknown.
- [ISSUE] #10126 (open): worktree teardown kills idle agent processes and the host logs it as a crash.
- [ISSUE] #8985, #9016 (closed), CHANGELOG.md:37: idle forks and messages queued during fork start got stuck or failed.
- [D] CHANGELOG.md:218: a forked Claude session reran the source's scheduled tasks. Fixed.
- [D] CHANGELOG.md:288: copying long histories blocked the server, up to 5 s for one fork. Now sliced.
- [D] CHANGELOG.md:312: 3,953 leftover branches in one repository before branch cleanup existed.
- [D] CHANGELOG.md:1458: worktree grace period added after accidental archives destroyed worktrees.
- [ISSUE] #9661 (open): cannot fork or side-chat from an archived thread.
- [ISSUE] #6020 (open): no way to move a thread into a new managed worktree without forking.
- [S] Session ownership: forks are refused when bb cannot tell whose provider session a turn belongs to. T/thread-fork-history.ts:128-137,185-203. [I] An agent with its own loop and stateless APIs has no such session, so this whole class, and none/tip/checkpoint, falls away.

## Not established
- Behaviour was read, never run.
- Tip-fork mismatch during a running turn is inferred, not observed.
- Issue lists were only partly read; no comments read.
- Whether a fork into a new worktree is told its new path by the provider's own prompt.
