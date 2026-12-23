# Confining shell commands to one git worktree (Linux / Guix System)

Labels: [source] read in source; [docs] stated in docs; [run] run here; [inference].
Environment [run]: Linux 7.2.13 on Guix System, inside a `guix shell --container` (no caps, own user ns), bubblewrap 0.13.0 run straight from its existing /gnu/store path (it is not in the profile), git 2.55.0, Emacs 31.1.
Codex source: github.com/openai/codex @ eb8a1ed9c8a50a519e054ccc6f07c9e3f173be8d (2026-12-23), paths under codex-rs/.
srt source: github.com/anthropic-experimental/sandbox-runtime @ 47408b1994099a3c42dbb849e95d225dbfabaf2b.
Guix source: /home/stag/.config/guix/current/share/guile/site/3.0 (guix cff8eaaf48c5).
Local copies: /tmp/claude-1000/s/346669309136/scratchpad/research/confine/src . Test repos: .../confine/t and t2.

## 0. Facts about this environment only
- [run] `guix shell --container coreutils -- true` failed after 4.67 s, before any container was made: `symlink: Read-only file system: "/var/guix/profiles/per-user/stag/profiles/..."`. (Not the "utime" message reported earlier.) So the container start time of guix shell -C is UNMEASURED.
- [run] nested bwrap with user, pid, ipc, net namespaces and fresh /proc works here.
- [run] landlock_create_ruleset(VERSION) returns -1 EOPNOTSUPP.

## 1. What each confines
### bubblewrap
- [docs] protection "is entirely determined by the arguments passed" https://github.com/containers/bubblewrap README
- Base used in tests: `--ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --ro-bind W W --bind W/wt W/wt --unshare-user --unshare-pid --unshare-ipc --unshare-net --die-with-parent --new-session --chdir W/wt`
- Writes [run]: outside the worktree -> "Read-only file system"; /gnu/store too.
- Reads [run]: with `--ro-bind / /` dummy ~/.ssh/id_dummy and ~/.authinfo were printed. `--tmpfs $HOME` hides them. `--ro-bind /dev/null FILE` gives "Permission denied" when read, here.
- Env [run]: FAKE_API_KEY leaked by default; `--clearenv` + `--setenv` stops it.
- Processes [run]: with --unshare-pid only own pids seen, host pid "No such process". Without it, `kill -0` of a host process succeeded.
- Network [run]: with --unshare-net, host 127.0.0.1 server and host abstract Unix socket refused, own localhost server works, DNS fails. Without it, both host ones connect.
- Pathname Unix sockets are NOT covered by --unshare-net or read-only binds [run]: `emacsclient -s SOCK -e ...` from the sandbox, net unshared, everything read-only, connected to a private test daemon and wrote a file outside (rc=0). With `--tmpfs` over the socket's directory: "can't find socket".
- Same [run]: Guix daemon socket was connectable. Applies equally to D-Bus, Wayland, pipewire, ssh-agent, gpg-agent in /run/user/UID and /tmp/.X11-unix [inference]. bwrap README warns that a bound D-Bus socket can run commands via systemd [docs].
- `--new-session` needed against TIOCSTI [docs, README].
### guix shell --container [source: guix/scripts/environment.scm 766-1026; gnu/build/linux-container.scm; docs: info guix "Invoking guix shell"]
- Unshares cgroup mnt pid ipc uts user net. Allowlist file system: tmpfs root (read-only), closure of the profile only, tmpfs HOME, /tmp, /run/user/UID; cwd shared WRITABLE unless --no-cwd. So ~/.ssh, ~/.authinfo, emacs socket, D-Bus, X11 path sockets are absent by default. Environment is purged except --preserve; TMPDIR etc set to /tmp.
- --share=SRC[=DST] writable, --expose read-only, layered after cwd, so an --expose can sit on top of the writable cwd [source 903-915].
- -N keeps the host net namespace: host localhost and abstract sockets become reachable [source; behaviour inferred from the bwrap run].
- -W (--nesting) maps the daemon socket and the whole store, and ~/.cache/guix WRITABLE.
- No seccomp; "TODO: Manage capabilities", "TODO: Initialize cgroups".
- /tmp is tmpfs size=10% of RAM, mode 755.
- Relays only SIGINT and SIGTERM. No PDEATHSIG seen in the parts read: SIGKILL of the guix process may leave the container running [inference, not run].
### Landlock
- [source] all seven x86_64 kernel configs this Guix ships have CONFIG_SECURITY_LANDLOCK=y but CONFIG_LSM="yama,loadpin,safesetid,integrity,apparmor,selinux,smack,tomoyo" (no landlock): gnu/packages/aux-files/linux-libre/*x86_64.conf (other architectures not checked). [run] /proc/config.gz of this kernel says the same; no lsm= in /proc/cmdline; syscall EOPNOTSUPP.
- [docs] EOPNOTSUPP = "supported by the kernel but disabled at boot time"; fix is adding landlock to `lsm=` boot parameter. https://docs.kernel.org/userspace-api/landlock.html . On Guix: kernel-arguments in operating-system + reboot [inference].
- [docs] No env, no pid hiding; abstract sockets and signals from ABI 6; pathname Unix sockets only from ABI 9; UDP from ABI 10. stat, chmod etc cannot be restricted.
- landrun: denies by default, passes no env by default; `--best-effort` runs UNSANDBOXED when Landlock is missing [docs https://github.com/Zouuup/landrun]. No landrun package found in this Guix.
### Unconfined with approval
- Confines nothing. An approved `make test` runs whatever the worktree holds [inference].

## 2. Git worktrees [run]
.git file = `gitdir: MAIN/.git/worktrees/wt`; commondir there = `../..`.
| writable besides worktree | result |
|---|---|
| nothing | status, diff, log work; add fails on index.lock |
| + worktrees/wt | add fails: cannot insert in object database |
| + objects | add works; commit fails on refs/heads/topic.lock |
| + refs/heads | commit fails appending logs/refs/heads/topic |
| + logs | commit works (prints a harmless packed-refs.lock error, rc 0) |
- Binding only the one ref file does not work: git makes topic.lock beside it.
- With that set: could move branch `main` with update-ref, create branches, and rename away an object of main. hooks/ and config stayed read-only. pack-refs and stash failed.
- GIT_OBJECT_DIRECTORY private + GIT_ALTERNATE_OBJECT_DIRECTORIES=main objects: add and write-tree work without writing the main store.
### Escapes demonstrated
1. Replace the worktree's `.git` file (it is inside the writable worktree) with `gitdir: ev`, ev/config having core.fsmonitor=script. Next unconfined `git status` ran the script. **Merely `find-file` on a file of the worktree in emacs -Q ran it, through VC** (t2/ESC1).
2. worktrees/wt writable: rewrite `commondir` to a fake copy with an evil config. Unconfined git status ran it, although main config was read-only.
3. Relative core.hooksPath (husky style): hook written in the worktree ran on an unconfined commit.
### Protection verified
- `--ro-bind` of .git, commondir, gitdir on themselves after the writable bind: write fails EROFS, mv and rm fail EBUSY.
- Unconfined commit with `-c core.hooksPath=/dev/null -c core.fsmonitor=false` did not run an installed pre-commit hook.
- bwrap creates a missing bind target on the host: a 0-byte config.worktree was left behind. srt cleans these up; Claude docs list leftovers as a known symptom.
### Agents
- Codex: `.git`, and the gitdir the .git file points to, read-only under writable roots [source protocol/src/permissions.rs 1071, 2799-2818; linux-sandbox/README.md]. So commits need escalation.
- Claude Code: in a linked worktree allows writes to the main shared .git, but hooks/ and config denied [docs, via search excerpt of settings-reference/worktrees]. .git file denied for writing [source srt linux-sandbox-utils.ts DotGitKind]. Docs warn planted git data can run programs outside later: https://code.claude.com/docs/en/sandbox-reference.md

## 3. What breaks
- HOME caches: read-only -> mkdir ~/.cache fails [run]; npm cache likewise [run]. Fix: private tmpfs or per-project HOME/XDG_CACHE_HOME; do not share the real cache writable (Claude docs: keep off PATH).
- /tmp: private tmpfs works [run]; bwrap tmpfs was half of RAM (7.7G). Unix socket path names shared through /tmp stop working [inference].
- make+gcc, ERT, node localhost server+client all pass with HOME, /run as tmpfs, net unshared, PATH resolved to store paths [run]. Profile symlinks under HOME vanish, so resolve them first.
- guix inside: `guix shell` failed writing /var/guix/profiles/per-user with daemon socket visible [run; the inner container is also read-only there]; "failed to connect" with socket masked [run]. Fix: compute the environment outside, pass it in. Exposing the socket lets a command ask the host daemon to build, incl. fixed-output downloads, i.e. network by proxy [inference].
- Network: package installs fail (DNS) [run]. Fix: agents use a proxy with allowed hosts; or ask per command.
- Host localhost services (databases): not reachable [run]. Codex with network restricted also blocks bind/listen/connect by seccomp, so even own localhost servers fail [source linux-sandbox/src/seccomp.rs].
- Nested sandboxes: nested bwrap works [run]; `--disable-userns` stops it with ENOSPC [run]. Claude blocks by default; Chromium needs --no-sandbox, podman exclusion [docs].
- userns disabled: guix checks unprivileged_userns_clone and exits with a message [source]; Ubuntu AppArmor restriction needs a profile [docs Claude, Codex]. Probe by running `bwrap ... true`.
- docker, ssh push, gpg signing: fail, run outside after approval [docs Claude troubleshooting].

## 4. Start cost [run], 60 runs each, median / p95
sh 1.6/1.9 ms; bwrap ro-/ 4.6/5.2; bwrap without net ns 6.0/8.1; full 6.8/7.4; minimal root 6.5/8.9. So about 5 ms added.
guix shell -C: not measurable (above). Landlock: not measurable (disabled).

## 5. Deciding, and failure
- Codex [source core/src/tools/orchestrator.rs, tools/sandboxing.rs, sandboxing/src/violation.rs]: requirement is Skip / NeedsApproval / NeedsHumanApproval / Forbidden. First attempt sandboxed. Denial is GUESSED: nonzero exit and output containing "operation not permitted", "permission denied", "read-only file system", "seccomp", "sandbox", "landlock", "failed to write file" (or SIGSYS). Under Never and OnRequest it does not retry; the denial and output are returned and the model may ask for escalation explicitly. Under UnlessTrusted/granular it asks "command failed; retry without sandbox?" and reruns unsandboxed. Never retries unsandboxed when read denials are configured, except network approval inside the same sandbox. Missing bwrap: bundled one + startup warning.
- Codex modes read-only / workspace-write / danger-full-access; policies on-request, never [docs https://learn.chatgpt.com/docs/sandboxing].
- Claude Code [docs sandboxing, sandbox-setup, sandbox-reference]: off by default; permission first, sandbox second; optional auto-allow of sandboxed commands; after failure the model may ask to rerun unsandboxed, prompt says "unsandboxed"; can be turned off (allowUnsandboxedCommands=false). If the sandbox is unavailable, commands run UNSANDBOXED by default unless failIfUnavailable. States that it "isn't a security boundary". Hides ~/.ssh, ~/.gnupg, ~/.aws etc by default, but the list does not name ~/.authinfo.
- srt blocks socket(AF_UNIX) by seccomp by default on Linux, README; inherited descriptors not covered.

## 6. Stopping, time, output [run, Emacs 31.1 make-process, connection-type pipe]
| stop method | children alive of 2 (one plain, one setsid) |
|---|---|
| unconfined delete-process | 1 (the setsid one) |
| unconfined kill -PGID | 1 |
| timeout -k | 1 |
| bwrap --unshare-pid --die-with-parent, delete-process | 0 |
| same, SIGTERM or SIGINT to bwrap | 0 |
| bwrap --unshare-pid WITHOUT --die-with-parent, delete-process | 2 |
- So the pid namespace AND --die-with-parent are both needed. A graceful SIGTERM does not reach the command: bwrap dies and the kernel kills the rest [inference from the run].
- Output: process filter counting bytes then delete-process stopped `yes` at 1,048,576 bytes (cap 1,000,000) in 0.084 s; overshoot is a read chunk.
- Main shell exit is seen at 0.01 s even if a background child holds stdout; in bwrap that child dies with the namespace [second half: inference].
- Codex: default timeout 10 s (exec.rs), kills process group, waits 2 s to drain, unified exec keeps 1 MiB, 10,000 tokens to the model, 64 processes [source]. Claude: 2 min default, 10 min max; 30,000 chars, rest to a file [docs tools-reference/env-vars].
- No memory/CPU/process-count bound from bwrap; needs cgroups or ulimit [inference].

## 7. Recommendation [inference from the above]
bwrap, allowlisted reads, network off, git metadata read-only, harness does the commits. See report.

## Not established
guix shell -C start time and its kill behaviour; Landlock behaviour; real X11/Wayland/D-Bus reachability; big test suites (cargo, browsers); behaviour outside this outer container; full text of Claude's settings entries for linked worktrees (search excerpt only); Guix online manual returned 403, the installed info manual was read instead.

## Side effects
The two `guix shell coreutils` runs may have built a small profile in /gnu/store through the daemon. One cleanup command containing `rm` was refused by a safety check and not run; test directories are left in place.
