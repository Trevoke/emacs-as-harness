# Efrit (and LispM): how a model changes live Emacs — full notes

Commits: Efrit a4d900147f4183135a4de7ca6d6d12e15d612011 (E:), LispM 6672575f59dd6b9d001d11cba67ce4089f5b5b29 (L:).
Clones: /tmp/claude-1000/s/346669309136/scratchpad/research/efrit/{efrit,lispm}. Neither was loaded or run.
Marks: [S] read in source, [D] stated in docs/issue data, [R] run (scripts and output at the end), [I] inference.
Emacs 31.1, `emacs -Q --batch`. No interactive session was tested.

## 1 Evaluation
Efrit eval_sexp
- [S] E:lisp/interfaces/efrit-do-handlers.el:327-349 checks only that the text reads, then calls efrit-tools-eval-sexp.
- [S] E:lisp/core/efrit-tools.el:289-320 rate limit, enabled flag, eval. :303 "Security check removed - trust Claude to do the right thing"; also :80, :272, :287.
- [S] `(eval sexp t)` lexical, E:lisp/core/efrit-tools.el:233-234. No `let`, save-excursion or save-window-excursion around it, so point, current buffer, window changes persist.
- [S] Only the FIRST form is evaluated: :185-193 takes car of read-from-string. efrit-tools--safe-read (:174), which rejects trailing data, is defined but has no caller. Later forms are dropped silently. [R R1]
- [S/I] Current buffer: neither the loop nor the dispatcher selects one (E:lisp/core/efrit-loop.el:391-444, efrit-do-dispatch.el:158-243). Tools run inside the url-retrieve callback whose current buffer is the HTTP response (E:lisp/core/efrit-api.el:138-160, comment says callbacks may change buffer). So the default is probably the response buffer. Not run.
- [S] efrit-channel instead evaluates every form in the selected window's buffer (E:lisp/efrit-channel.el:178-200), captures *Messages*, returns a snapshot, does NOT stub prompts, has no Elisp-side timeout.
- [S] The channel's timeout is an `alarm` on the emacsclient process (E:bin/efrit:103-116); docs/CHANNEL.md:42-43 "never a hang" is true of the client only. [I] Emacs keeps evaluating.
- [S] Output: value by %S cut at 4000 characters (:96, :241-246). princ and message output are not captured by eval_sexp. Errors become a string (:255-268), no backtrace.
- [S] Synchronous on the main thread; 30 s with-timeout (:87, :227-240), default on.
- [R] with-timeout does not interrupt a busy loop (A1) or call-process (A3); it does interrupt code that waits via sit-for / accept-process-output / sleep-for (A2, A2b, A3b). SECURITY.md "automatically timeout after 30 seconds to prevent runaway code" is therefore false for loops; the source comment at efrit-do-handlers.el:353-359 itself says timers never fire in call-process. README.md:374-378 repeats the claim.
- [R] A timeout leaves the changes made before it (A4); deferred work escapes it (A5).
- [S] Same ineffective pattern is still in efrit-tool-run-git (E:lisp/core/efrit-tool-utils.el:367-374: with-timeout around call-process).
- Quit: [S] nothing in E:lisp binds inhibit-quit to nil (grep: no hits). [R Q1] filters, sentinels and timers all run with inhibit-quit t; [R Q2] a pending C-g is then ignored by a busy loop. [I] so SECURITY.md's "use C-g" advice is unreliable for the async path. Counter-evidence: [D] issue ef-lx4c saw C-g unwind a tool, live. Unresolved.
- [S] quit is now turned into a tool result ending the turn (E:lisp/core/efrit-loop.el:421-429); `(error ...)` handlers do not catch quit [R Q4].
Prompts
- [S] E:lisp/core/efrit-tools.el:195-220: 15 functions are globally `fset` to error stubs during the eval.
- [R] Not covered: read-key-sequence, read-key-sequence-vector, read-char-exclusive, recursive-edit (hung until killed). A prompt deferred by run-at-time escapes. Stubs are visible to every timer that runs while the code waits, i.e. another conversation or the user's own prompt. A redefinition made by the code is reverted.
- [R] `inhibit-interaction` = t is Emacs's own switch: covers y-or-n-p, read-string, completing-read, read-char, read-char-exclusive, read-event, read-command, read-file-name; NOT read-key-sequence, read-key, recursive-edit. It is an ordinary error, can be rebound by the code, and the binding is seen by timers running meanwhile.
- [R] kill-buffer on a modified file buffer returned t in batch with no prompt; interactive behaviour not tested.
Debugger: [S] eval is inside condition-case error. [R D1] with debug-on-error t a handled error does not enter the debugger; [R D3] code calling the debugger does. D2 (debug-on-signal) also gave no entry in this batch test; do not rely on it.
What can stop a loop
- [R W1] SIGUSR2 from an outside process with debug-on-event = sigusr2 stopped a busy loop in 0.4 s though inhibit-quit was t. It left debug-on-quit t and enters `debugger`, so both must be handled. [R W2] It did not stop call-process (ran 2.0 s). Batch only.
- [R L1/L2] rewriting `while` with a deadline check stops loops in the submitted code, not in functions it calls. Recursion is bounded by Emacs (L3).
- [R t7] binding inhibit-quit nil inside a filter makes C-g work.
LispM
- [S] eval_elisp L:lisp/lispm-tools.el:641-709: all forms, lexical, standard-output captured, backtrace by handler-bind (20 frames), default-directory = agent root; no buffer selected; no prompt blocking; NO timeout on synchronous code: lispm-eval-timeout 120 s (:537) is only for a promise (lispm-async).
- [S] L:lisp/lispm-tool-core.el:528-542, 622-650: inhibit-quit t around bookkeeping, nil around the tool only, pending C-g saved; quit becomes "What it did until then stands."
- [S] run_elisp: fresh batch Emacs in another process (L:lisp/lispm-elisp-worker.el:71-93), killable. [D] README.org:471-479.
- [S] run_lisp: allowlist checker (L:lisp/lispm-lisp-check.el:82-244), quit cannot be handled (:166). It cannot pause, so it is rerun from the start with recorded results after each approval (DESIGN.org:387-396; L:lisp/lispm-lisp.el:433-458). [D] DESIGN.org:1177-1181 "an allowlist, not a proof"; huge make-list can still hold Emacs.

## 2 Safety checks
- [S] Efrit's eval_sexp has NO pattern check. efrit-tools-require-confirmation (:101) is documented as requiring confirmation for destructive operations and is never read (grep: definition only). SECURITY.md item 4 "Efrit asks for confirmation on dangerous operations" is wrong: only when the model calls confirm_action. SECURITY.md elsewhere says plainly "no sandbox".
- [S] shell_exec: first word in an allowlist (including python3, git, find, ssh, docker, emacs) plus unanchored forbidden regexps (E:lisp/interfaces/efrit-do-handlers.el:129-168, 256-286). [R, my re-creation with the same logic] `ls ; rm notes`, `ls && rm notes`, `find . -delete`, `python3 -c ...` pass; harmless `git log --grep=result`, `grep -r issue src`, `ls result` are refused because "su" matches inside words. eval_sexp can call shell-command and skips all of it [I].
- [S] SECURITY.md says `rm -rf /` and `halt` are always blocked patterns; neither is in the pattern list. They fail only because their first word is not listed.
- [S] File tools are confined to the project root (E:lisp/core/efrit-tool-utils.el:148-203); eval_sexp is not. read_image opts out (E:lisp/tools/efrit-tool-read-image.el:89-100).
- [R N*] A name scan is defeated by (funcall (intern "delete-file") "x"), a concatenated name, eval of read text, running whatever a key is bound to, a timer or hook given an interned name, and an unlisted function that does the same thing.
- [S] LispM scans names only to WARN (L:lisp/lispm-tools.el:431-535) and does not reclassify the call; DESIGN.org:530-547 says what Lisp touches cannot be told before it runs. Evaluated code can change the agent's own policy (same place).

## 3 Approval
Efrit
- [S] confirm_action is a tool the MODEL chooses to call (E:lisp/tools/efrit-tool-confirm-action.el). Shows model-written action, at most 10 details then "... N more ..." (:102-111), severity chosen by the model; for "info" the details are not shown at all (:138-142). It shows no code and is linked to no later call, so the model can run anything afterwards, or ignore a refusal. Refusal and 300 s timeout return confirmed=false (:169-188, :249-251).
- [S] It blocks: y-or-n-p / completing-read / read-string from the tool loop. show_diff_preview waits with sit-for 0.1 in a loop (E:lisp/tools/efrit-tool-show-diff-preview.el:305-319), with single global state variables, and applies nothing itself.
- [S] The model picks options; anything other than "yes" counts as not confirmed (:154), so custom options such as "Proceed" can never confirm.
- [S] fetch_url / web_search ask by y-or-n-p (E:lisp/tools/efrit-tool-fetch-url.el:95, efrit-tool-web-search.el:219).
LispM
- [S] The harness decides by tool class; exec asks by default. The exact call input is stored in the pending table and that object is what runs (L:lisp/lispm-turns.el:823-833, 929), so the model cannot alter an approved call. After a restart the input is read back from the transcript file (L:lisp/lispm-approval.el:286-330) [I: which anything able to edit that file could change].
- [S] Chat box shows the first 30 lines, then "… +N lines" (L:lisp/lispm-chat-view.el, body `seq-take body 30`), and points to the full call in the transcript.
- [S] Granularity: once; "always" = tool, but for exec = this exact input (L:lisp/lispm-tool-permissions.el:94-112), per agent, until Emacs exits. `why` is ignored in the comparison.
- [S] Does not block; DENIED returns the reason to the model (L:lisp/lispm-approval.el:186-219). TODO change to APPROVED, RUNNING or DONE all approve (:545-547). Approval events are logged with time, scope, source (:156-184).
- [R Z, Z2] Even with fixed text the effect depends on state at run time: a variable or macro changed between approval and run changes what happens.

## 4 Checkpoints, undo
Efrit
- [S] checkpoint = `git stash push --include-untracked` (E:lisp/tools/efrit-tool-checkpoint.el:110-135). Never applied back. [R] The user's uncommitted work disappears from the tree at checkpoint time.
- [S] restore = stash pop/apply (:137-141, :240-242). [R] It re-adds the stashed edits and does NOT remove what the agent did since (other file edits and new files stay). If the agent touched the same file, git refuses: exit 1. The schema text "this undoes all changes back to the checkpoint" (E:lisp/core/efrit-do-schema.el:299-306) is false.
- [S] Clean tree: "No changes to checkpoint" (:119-120), so no restore point in the commonest case. max-age-hours (:36) has no other use.
- [S] Commands use the current global project root, not the recorded project_root (:192 written, not used at :206-259).
- [S] undo_edit: whole earlier file content, 5 versions per file, only for edit_file/create_file (E:lisp/tools/efrit-tool-undo-edit.el:38-41,110-189; edit-file.el:178; create-file.el:95). Restores without checking whether the file changed since. Buffers visiting the file are not touched: files written with with-temp-file (edit-file.el:174), so unsaved buffer edits are ignored [I].
- [S] Nothing covers variables, functions, hooks, timers, modes, keys, windows, processes, unsaved buffers.
LispM
- [S] Per-turn: buffer text before first tool edit, in memory (L:lisp/lispm-tool-core.el:730-749) and git tree snapshots at turn start and end in a separate repository (L:lisp/lispm-journal.el:21-43). Revert is planned first, checks current = after-turn content, three-way merges, conflicts abort before writing (:774-863). DESIGN.org:1182-1186 still says everyone's changes are reverted with the turn; the source now filters by who touched each file (:582-595).
- [S] No live state (variables, hooks...) covered either. "Rollback covers what eval_elisp changed" (DESIGN.org:694) means files.

## 5 Concurrency
Efrit
- [S] efrit-do: one global active session; others queue (E:lisp/core/efrit-session-core.el:81-155; efrit-do.el:796-806). The per-session queue code only logs; it does not start anything (efrit-do-queue.el:157-184).
- [S] REPL sessions are separate, kept in a hash table, and guarded only against a second input to the SAME session (E:lisp/core/efrit-repl-loop.el:55, 119-147). Two REPLs plus an efrit-do can interleave; no lock on Emacs.
- [S] Shared globals: circuit-breaker counts (efrit-do-circuit-breaker.el:85-114), eval count (efrit-tools.el:128-137; its reset function has no caller, so the 100-eval limit is per Emacs process, not per session), project root ([D] open issue ef-5zd), diff preview state, TODO list.
- [I] Within one synchronous eval Emacs is atomic; any wait (sit-for, accept-process-output, a prompt) lets other conversations' callbacks run in the middle. [R] shown for stubs and inhibit-interaction.
LispM
- [S] conflict classes parallel/resource/editor (L:lisp/lispm-tool-core.el:311-357); eval_elisp is `editor`. Compared only with the same agent's active calls (L:lisp/lispm-turns.el:783-804, 855-896). No lock between agents found.

## 6 Narrow tools and restoring (all [R], t3/t6)
| Operation | Record | Restore | Trap seen |
|---|---|---|---|
| Set variable | bound?, buffer-local?, default, value (copy) | setq / set-default / kill-local-variable / makunbound | automatic buffer-local: setting back leaves it local (V4); list mutated in place corrupts record (V6), copy-tree helps |
| Set user option | plus custom-set function, customized-value/saved-value/theme-value | call :set, put properties back (RB1) | plain setq skips :set (V1); customize-set-variable leaves customized-value (V2) |
| Key | binding in that map only, and whether it was there | keymap-set old, or keymap-unset with REMOVE | nil binding shadows parent (K2); lookup returns inherited value (K1,K3); binding over prefix hides submap but the map object restores it (K4) |
| Toggle global minor mode | mode value, also modes it changes | call mode function | off/on not always clean: fido turned off leaves icomplete changed; save-place leaves hooks; which-key, winner, cua leave internals. Setting only the variable does nothing (MM4) |
| Major mode | mode + all buffer-locals | partial only | locals lost (M1) |
| Define function | function cell without advice, or unbound | defalias old | objects already held keep old code (F3); fset drops advice (F2) |
| Hook add/remove | which function, was present | targeted remove-hook/add-hook | restoring whole value loses others' additions (H1) |
| Cancel timer | timer object | timer-activate works (TM) | effects already fired are not undone |
| Edit buffer text | text or change group | atomic-change-group (B1), one undo step (B2) | |
| Window layout | current-window-configuration | works | killed buffer is not back (W) |
| Theme | custom-enabled-themes | disable-theme (TH) | tested list only, not faces |
| Kill buffer/process, call command, save file, send network | - | not restorable in general [I] | |
- Later change by someone else: naive restore overwrites it (V7); compare current value with the value we set, and refuse if different (V8).

## 7 Pitfalls (from E:.beads/issues.jsonl [D], unless marked)
- ef-bdg: model used read-string via eval, froze Emacs 30 s. ef-3gv: with-timeout did not stop call-process; frozen 12 minutes; killing the shell left an orphan grep. ef-b10b: synchronous file walk froze 40 s+. ef-lx4c: C-g unwound the loop; session silently dead. ef-5o5: no wall-clock limit. ef-5zd (open): project root leaks across sessions. ef-6dt: log lines without session id. ef-c1h: user could not see which steps ran. ef-0cm: symlinked root broke path check. ef-mch: "eval is unbounded".
- LispM git log: 8c087e6 and 54b1496 (say when eval writes; reduce repeated approval prompts and record decisions), e70c751 (serialize async tool calls).
- GitHub issue lists: https://github.com/steveyegge/efrit/issues?q=is%3Aissue (13, none about this); https://github.com/LispMachineLab/lispm/issues?q=is%3Aissue (page 1 of 2 seen; #217 per-turn provenance and 3-way revert, #269 async permission queue).

## Experiment code and output

### t1.el
```elisp
;;; -*- lexical-binding: t -*-
(defmacro T (name &rest body) `(princ (format "%s: %S\n" ,name (condition-case e (progn ,@body) (quit (list 'QUIT e)) (error (list 'ERR e))))))
(defun el (s) (- (float-time) s))
;; 1 timeout
(T "A1 with-timeout 0.3 on pure busy loop bounded at 1.5s"
   (let ((s (float-time))) (list (with-timeout (0.3 'timed-out) (while (< (el s) 1.5)) 'loop-ran-to-end) (format "%.1f" (el s)))))
(T "A2 with-timeout 0.3 on loop calling sit-for"
   (let ((s (float-time))) (list (with-timeout (0.3 'timed-out) (while (< (el s) 1.5) (sit-for 0.01)) 'loop-ran-to-end) (format "%.1f" (el s)))))
(T "A2b same with accept-process-output"
   (let ((s (float-time))) (list (with-timeout (0.3 'timed-out) (while (< (el s) 1.5) (accept-process-output nil 0.01)) 'loop-ran-to-end) (format "%.1f" (el s)))))
(T "A3 with-timeout 0.3 on call-process sleep 1"
   (let ((s (float-time))) (list (with-timeout (0.3 'timed-out) (call-process "sleep" nil nil nil "1") 'ran-to-end) (format "%.1f" (el s)))))
(T "A3b with-timeout 0.3 on sleep-for 1"
   (let ((s (float-time))) (list (with-timeout (0.3 'timed-out) (sleep-for 1) 'ran-to-end) (format "%.1f" (el s)))))
(defvar half nil)
(T "A4 timeout leaves partial effects" (setq half nil) (list (with-timeout (0.2 'timed-out) (push 1 half) (sit-for 1) (push 2 half)) half))
(T "A5 deferred work escapes timeout & condition-case" (setq half nil)
   (with-timeout (0.1 nil) (run-at-time 0.2 nil (lambda () (push 'later half)))) (let ((b half)) (sit-for 0.4) (list 'at-return b 'afterwards half)))
;; quit
(T "Q1 inhibit-quit in process filter/sentinel/timer"
   (let (r) (let ((p (make-process :name "x" :command '("echo" "hi") :filter (lambda (_ _) (push (cons 'filter inhibit-quit) r)) :sentinel (lambda (_ _) (push (cons 'sentinel inhibit-quit) r)))))
     (run-at-time 0 nil (lambda () (push (cons 'timer inhibit-quit) r)))
     (dotimes (_ 20) (accept-process-output p 0.02)) (sit-for 0.05) (nreverse r))))
(T "Q2 pending C-g, inhibit-quit t: busy loop"
   (let ((s (float-time)) (r nil)) (condition-case nil (let ((inhibit-quit t)) (setq quit-flag t) (while (< (el s) 0.5)) (setq r (list 'loop-finished (format "%.1f" (el s)))) (setq quit-flag nil)) (quit (setq r 'quit))) r))
(T "Q3 pending C-g, inhibit-quit nil: busy loop"
   (let ((s (float-time))) (condition-case nil (progn (setq quit-flag t) (while (< (el s) 0.5)) 'loop-finished) (quit (list 'quit (format "%.1f" (el s)))))))
(T "Q4 condition-case error does not catch quit" (condition-case nil (condition-case nil (signal 'quit nil) (error 'caught-as-error)) (quit 'escaped-to-outer-quit)))
(T "Q5 with-local-quit inside inhibit-quit t"
   (let ((s (float-time)) (inhibit-quit t)) (prog1 (list (with-local-quit (setq quit-flag t) (while (< (el s) 0.5)) 'loop-finished) (format "%.1f" (el s))) (setq quit-flag nil))))
;; watchdog
(defvar dbg nil)
(T "W1 external SIGUSR2 breaks busy loop even with inhibit-quit"
   (let ((s (float-time)) (debug-on-event 'sigusr2) (odq debug-on-quit)
         (debugger (lambda (&rest a) (push (car a) dbg) (throw 'watchdog 'killed-by-signal))))
     (start-process "w" nil "sh" "-c" (format "sleep 0.4; kill -USR2 %d" (emacs-pid)))
     (prog1 (list (catch 'watchdog (let ((inhibit-quit t)) (while (< (el s) 3)) 'loop-finished)) (format "%.1f" (el s)) 'debugger-args dbg 'debug-on-quit-left debug-on-quit 'inhibit-quit inhibit-quit)
       (setq debug-on-quit odq quit-flag nil inhibit-quit nil))))
;; reading
(T "R1 only first form of string is read (Efrit parse)" (car (read-from-string "(setq a 1) (setq b 2)")))
;; debugger
(T "D1 debug-on-error with condition-case error"
   (let* ((hit nil) (debug-on-error t) (debugger (lambda (&rest a) (setq hit t)))) (condition-case nil (eval '(car 1) t) (error nil)) (list 'debugger-entered hit)))
(T "D2 debug-on-signal t" (let* ((hit nil) (debug-on-error t) (debug-on-signal t) (debugger (lambda (&rest a) (setq hit t)))) (condition-case nil (eval '(car 1) t) (error nil)) (list 'debugger-entered hit)))
(T "D3 code calls (debug)" (let* ((hit nil) (debugger (lambda (&rest a) (setq hit t)))) (condition-case nil (eval '(funcall debugger 'x) t) (error nil)) (list 'debugger-entered hit)))
```
Output:
```
A1 with-timeout 0.3 on pure busy loop bounded at 1.5s: (loop-ran-to-end "1.5")
A2 with-timeout 0.3 on loop calling sit-for: (timed-out "0.3")
A2b same with accept-process-output: (timed-out "0.3")
A3 with-timeout 0.3 on call-process sleep 1: (ran-to-end "1.0")
A3b with-timeout 0.3 on sleep-for 1: (timed-out "0.3")
A4 timeout leaves partial effects: (timed-out (1))
A5 deferred work escapes timeout & condition-case: (at-return nil afterwards (later))
Q1 inhibit-quit in process filter/sentinel/timer: ((timer . t) (filter . t) (sentinel . t))
Q2 pending C-g, inhibit-quit t: busy loop: (loop-finished "0.5")
Q3 pending C-g, inhibit-quit nil: busy loop: (quit "0.0")
Q4 condition-case error does not catch quit: escaped-to-outer-quit
Q5 with-local-quit inside inhibit-quit t: (nil "0.0")
W1 external SIGUSR2 breaks busy loop even with inhibit-quit: (QUIT (quit))
R1 only first form of string is read (Efrit parse): (setq a 1)
D1 debug-on-error with condition-case error: (debugger-entered nil)
D2 debug-on-signal t: (debugger-entered nil)
D3 code calls (debug): (debugger-entered t)
```

### t2.el
```elisp
;;; -*- lexical-binding: t -*-
(defmacro T (name &rest body) `(princ (format "%s: %S\n" ,name (condition-case e (progn ,@body) (quit (list 'QUIT e)) (error (list 'ERR e))))))
(defconst blocked '(read-string read-from-minibuffer y-or-n-p yes-or-no-p completing-read completing-read-multiple read-char read-char-choice read-key read-event read-number read-passwd read-answer read-multiple-choice map-y-or-n-p))
(defun with-stubs (thunk) ; my own re-creation of the technique, not Efrit's code
  (let ((saved (mapcar (lambda (f) (cons f (symbol-function f))) blocked)))
    (unwind-protect (progn (dolist (f blocked) (fset f (lambda (&rest _) (error "STUB %s" f)))) (funcall thunk))
      (dolist (p saved) (fset (car p) (cdr p))))))
(dolist (form '((y-or-n-p "?") (funcall (intern "y-or-n-p") "?") (read-file-name "f") (read-buffer "b") (read-command "c") (read-variable "v") 
   (call-interactively 'find-file) (with-current-buffer (generate-new-buffer "m") (setq buffer-file-name "/tmp/zz") (insert "x") (kill-buffer))))
  (T (format "S %S" form) (with-stubs (lambda () (eval form t)))))
(defvar seen nil)
(T "S-global: another party's timer hits the stub while eval waits" (setq seen nil)
   (run-at-time 0.05 nil (lambda () (setq seen (condition-case e (y-or-n-p "user's own?") (error e))))) (with-stubs (lambda () (sit-for 0.2))) seen)
(T "S-escape: deferred prompt runs after stubs gone" (setq seen nil)
   (with-stubs (lambda () (run-at-time 0 nil (lambda () (setq seen (if (string-match-p "STUB" (prin1-to-string (symbol-function 'y-or-n-p))) 'stubbed 'real-y-or-n-p-reachable)))))) (sit-for 0.05) seen)
(T "S-swallow: ignore-errors hides the stub" (with-stubs (lambda () (ignore-errors (y-or-n-p "?")) 'carried-on)))
(T "S-lost: legit redefinition during eval is undone" (with-stubs (lambda () (fset 'read-answer 'user-new-def))) (eq (symbol-function 'read-answer) 'user-new-def))
(T "I1 inhibit-interaction covers minibuffer/reads" 
  (mapcar (lambda (f) (list f (condition-case e (let ((inhibit-interaction t)) (eval f t)) (inhibited-interaction 'inhibited) (error (car e)))))
    '((y-or-n-p "?") (yes-or-no-p "?") (read-string "?") (completing-read "?" nil) (read-file-name "?") (read-char) (read-event) (read-command "?") (sit-for 0))))
(T "I2 is inhibited-interaction an error condition" (get 'inhibited-interaction 'error-conditions))
(T "I3 code can rebind it" (let ((inhibit-interaction t)) (eval '(let ((inhibit-interaction nil)) inhibit-interaction) t)))
(T "I4 inhibit-interaction dynamic binding also seen by timers during wait" (setq seen 'unset) (run-at-time 0.02 nil (lambda () (setq seen inhibit-interaction))) (let ((inhibit-interaction t)) (sit-for 0.1)) seen)
;; naive name check
(defun names (f) (cond ((symbolp f) (list f)) ((consp f) (append (names (car f)) (names (cdr f))))))
(let ((bad '(delete-file kill-emacs shell-command)))
 (dolist (c '("(delete-file \"x\")" "(funcall (intern \"delete-file\") \"x\")" "(funcall (intern (concat \"delete\" \"-file\")) \"x\")" "(eval (car (read-from-string \"(delete-file 1)\")))" "(call-interactively (key-binding (kbd \"C-x C-c\")))" "(mapc (symbol-function (intern-soft \"delete-file\")) nil)" "(run-at-time 0 nil (intern \"kill-emacs\"))" "(add-hook 'post-command-hook (intern \"kill-emacs\"))" "(dired-delete-file \"x\")" "(let ((s \"delete-file\")) (message s))"))
  (T (format "N %s flagged" c) (and (seq-intersection (names (car (read-from-string c))) bad) t))))
;; shell filter technique
(let ((ok '("ls" "git" "python3" "find" "echo" "grep")) (forb '("sudo" "su" "passwd" "mount" "\\$(" "`" "\\${")))
 (dolist (c '("ls; rm -r build" "find . -delete" "python3 -c 'print(1)'" "echo hi > notes.txt" "git log --grep=result" "grep -r issue src" "rm -rf /" "halt"))
  (T (format "SH %s" c) (cond ((not (member (car (split-string c)) ok)) 'refused-not-listed) ((seq-find (lambda (p) (string-match-p p c)) forb)) (t 'ALLOWED)))))
```
Output:
```
S (y-or-n-p "?"): (ERR (error "STUB y-or-n-p"))
S (funcall (intern "y-or-n-p") "?"): (ERR (error "STUB y-or-n-p"))
S (read-file-name "f"): (ERR (error "STUB completing-read"))
S (read-buffer "b"): (ERR (error "STUB read-from-minibuffer"))
S (read-command "c"): (ERR (error "STUB read-from-minibuffer"))
S (read-variable "v"): (ERR (error "STUB read-from-minibuffer"))
S (call-interactively 'find-file): (ERR (error "STUB completing-read"))
S (with-current-buffer (generate-new-buffer "m") (setq buffer-file-name "/tmp/zz") (insert "x") (kill-buffer)): t
S-global: another party's timer hits the stub while eval waits: (error "STUB y-or-n-p")
S-escape: deferred prompt runs after stubs gone: real-y-or-n-p-reachable
S-swallow: ignore-errors hides the stub: carried-on
S-lost: legit redefinition during eval is undone: nil
I1 inhibit-interaction covers minibuffer/reads: (((y-or-n-p "?") inhibited) ((yes-or-no-p "?") inhibited) ((read-string "?") inhibited) ((completing-read "?" nil) inhibited) ((read-file-name "?") inhibited) ((read-char) inhibited) ((read-event) inhibited) ((read-command "?") inhibited) ((sit-for 0) t))
I2 is inhibited-interaction an error condition: (inhibited-interaction error)
I3 code can rebind it: nil
I4 inhibit-interaction dynamic binding also seen by timers during wait: t
N (delete-file "x") flagged: t
N (funcall (intern "delete-file") "x") flagged: nil
N (funcall (intern (concat "delete" "-file")) "x") flagged: nil
N (eval (car (read-from-string "(delete-file 1)"))) flagged: nil
N (call-interactively (key-binding (kbd "C-x C-c"))) flagged: nil
N (mapc (symbol-function (intern-soft "delete-file")) nil) flagged: nil
N (run-at-time 0 nil (intern "kill-emacs")) flagged: nil
N (add-hook 'post-command-hook (intern "kill-emacs")) flagged: nil
N (dired-delete-file "x") flagged: nil
N (let ((s "delete-file")) (message s)) flagged: nil
SH ls; rm -r build: refused-not-listed
SH find . -delete: ALLOWED
SH python3 -c 'print(1)': ALLOWED
SH echo hi > notes.txt: ALLOWED
SH git log --grep=result: "su"
SH grep -r issue src: "su"
SH rm -rf /: refused-not-listed
SH halt: refused-not-listed
```

### t3.el
```elisp
;;; -*- lexical-binding: t -*-
(defmacro T (name &rest body) `(princ (format "%s: %S\n" ,name (condition-case e (progn ,@body) (quit (list 'QUIT e)) (error (list 'ERR e))))))
;; variables
(defvar v1 1) (defcustom c1 5 "d" :type 'integer :group 'emacs :set (lambda (s x) (set-default s x) (setq c1-side (* 10 x)))) (defvar c1-side 50)
(T "V1 setq on :set option skips side effect" (setq c1 7) (list c1 c1-side))
(T "V2 customize-set-variable leaves marks; plain setq back does not clear" (setq c1 5 c1-side 50) (customize-set-variable 'c1 9) (let ((a (list c1 c1-side (get 'c1 'customized-value)))) (setq c1 5) (list a 'after-setq-back c1 c1-side (get 'c1 'customized-value))))
(T "V3 setopt marks" (put 'c1 'customized-value nil) (setopt c1 8) (list c1 c1-side (get 'c1 'customized-value)))
(T "V4 automatic buffer-local: setq in one buffer; other buffer & default" 
   (with-temp-buffer (setq fill-column 33) (list 'local? (local-variable-p 'fill-column) 'default (default-value 'fill-column) 'restore-by-setq (progn (setq fill-column 70) (local-variable-p 'fill-column)) 'by-kill-local (progn (kill-local-variable 'fill-column) (local-variable-p 'fill-column)))))
(T "V5 previously unbound needs makunbound" (list (boundp 'zz-new) (progn (set 'zz-new nil) (boundp 'zz-new)) (progn (makunbound 'zz-new) (boundp 'zz-new))))
(T "V6 saved list mutated in place" (defvar l1 (list 1 2 3)) (let ((saved l1)) (setcar l1 'changed) (nconc l1 '(4)) saved))
(T "V6b copy-tree saves it" (setq l1 (list 1 2 3)) (let ((saved (copy-tree l1))) (setcar l1 'x) saved))
(T "V7 naive restore clobbers a later change" (setq v1 'orig) (let ((a-old v1)) (setq v1 'A) (setq v1 'B-later) (setq v1 a-old) v1))
(T "V8 compare-before-restore detects" (setq v1 'orig) (let ((old v1) (new 'A)) (setq v1 'A) (setq v1 'B-later) (if (equal v1 new) (setq v1 old) (list 'conflict v1))))
;; keys
(let ((m (make-sparse-keymap)) (p (make-sparse-keymap)))
  (define-key p (kbd "C-c a") 'parent-cmd) (set-keymap-parent m p)
  (T "K1 lookup in child returns inherited" (keymap-lookup m "C-c a"))
  (T "K2 after set, restoring by set nil vs unset-remove"
     (keymap-set m "C-c a" 'new) (let* ((n (keymap-lookup m "C-c a")) (x (progn (keymap-set m "C-c a" nil) (keymap-lookup m "C-c a"))) (y (progn (keymap-unset m "C-c a" t) (keymap-lookup m "C-c a")))) (list 'set n 'set-nil x 'unset-remove y)))
  (T "K3 restoring inherited value by set shadows parent" (keymap-set m "C-c a" 'parent-cmd) (define-key p (kbd "C-c a") 'parent-changed) (keymap-lookup m "C-c a")))
(T "K4 bind over prefix loses submap" (let ((m (make-sparse-keymap))) (keymap-set m "C-c x y" 'one) (keymap-set m "C-c x z" 'two) (let ((old (keymap-lookup m "C-c x"))) (keymap-set m "C-c x" 'cmd) (list (keymap-lookup m "C-c x y") 'restored (progn (keymap-set m "C-c x" old) (keymap-lookup m "C-c x y"))))))
(T "K5 key under non-prefix errors" (let ((m (make-sparse-keymap))) (keymap-set m "C-c x" 'cmd) (keymap-set m "C-c x y" 'one)))
;; functions, advice, hooks
(defun f1 () 'old) (advice-add 'f1 :around (lambda (o) (list 'adv (funcall o))))
(T "F1 defun keeps advice; restore through advice--cd*r + defalias" (let ((old (advice--cd*r (symbol-function 'f1)))) (eval '(defun f1 () 'new) t) (list (f1) (progn (defalias 'f1 old) (f1)))))
(T "F2 fset of plain def drops advice" (fset 'f1 (lambda () 'raw)) (f1))
(T "F3 hook already holding function object keeps the old one" (defun h1 () 'old) (let ((obj (symbol-function 'h1))) (eval '(defun h1 () 'new) t) (list (funcall obj) (h1))))
(defvar hk nil)
(T "H1 remove what was added keeps later additions; whole-value restore loses them" (setq hk '(a)) (let ((old hk)) (add-hook 'hk 'mine) (add-hook 'hk 'others) (list 'whole old 'targeted (progn (remove-hook 'hk 'mine) hk))))
(T "H2 lambda re-evaluated is removable (equal)" (setq hk nil) (add-hook 'hk (eval '(lambda () 1) t)) (remove-hook 'hk (eval '(lambda () 1) t)) hk)
(T "TM timer cancel and reactivate" (let* ((n 0) (tm (run-at-time 0.05 nil (lambda () (setq n 1))))) (cancel-timer tm) (sit-for 0.1) (let ((a n)) (timer-activate tm) (sit-for 0.1) (list a n))))
;; modes
(T "M1 text-mode kills buffer locals; going back does not bring them" (with-temp-buffer (emacs-lisp-mode) (setq-local my-x 1) (setq-local fill-column 44) (text-mode) (emacs-lisp-mode) (list (local-variable-p 'my-x) fill-column)))
(defun snap () (let ((h (make-hash-table :test 'eq))) (mapatoms (lambda (s) (when (and (boundp s) (not (keywordp s))) (puthash s (let ((x (ignore-errors (default-value s)))) (if (or (consp x) (stringp x) (vectorp x)) (ignore-errors (copy-tree x t)) x)) h)))) h))
(defun diffsnap (a b) (let (r) (maphash (lambda (k x) (unless (memq k '(gc-elapsed gcs-done e a b h r hist values obarray load-history current-load-list cons-cells-consed strings-consed symbols-consed string-chars-consed vector-cells-consed floats-consed intervals-consed memory-full features timer-list timer-idle-list internal-interpreter-environment match-data-- last-coding-system-used custom-delayed-init-variables)) (let ((y (gethash k a 'UNBOUND))) (unless (or (eq y 'UNBOUND) (equal-including-properties x y) (and (hash-table-p x) t)) (push k r))))) b) (sort r #'string<)))
(dolist (m '(delete-selection-mode transient-mark-mode electric-pair-mode show-paren-mode global-auto-revert-mode save-place-mode savehist-mode icomplete-mode fido-mode fido-vertical-mode ido-everywhere cua-mode global-hl-line-mode recentf-mode winner-mode windmove-mode tab-bar-mode menu-bar-mode global-display-line-numbers-mode which-key-mode xterm-mouse-mode auto-save-visited-mode context-menu-mode repeat-mode electric-indent-mode))
  (when (fboundp m) (T (format "MM %s off/on->back, globals left different" m)
    (let ((inhibit-message t)) (ignore-errors (autoload-do-load (symbol-function m))) (let* ((was (and (boundp m) (default-value m) t)) a b) (setq a (snap)) (funcall m (if was -1 1)) (funcall m (if was 1 -1)) (setq b (snap)) (list 'was was 'diff (diffsnap a b)))))))
(T "MM2 icomplete on, then fido on+off" (icomplete-mode 1) (fido-mode 1) (let ((x icomplete-mode)) (fido-mode -1) (list 'icomplete-while-fido x 'after icomplete-mode)))
(T "MM3 cua-mode with user's transient-mark-mode off" (transient-mark-mode -1) (cua-mode 1) (cua-mode -1) transient-mark-mode)
(T "MM4 minor mode set by variable only" (setq delete-selection-mode t) (list delete-selection-mode (memq 'delete-selection-pre-hook (default-value 'pre-command-hook))))
;; buffers
(T "B1 atomic-change-group reverts text on error" (with-temp-buffer (buffer-enable-undo) (insert "keep") (ignore-errors (atomic-change-group (erase-buffer) (insert "junk") (error "x"))) (buffer-string)))
(T "B1b same with undo disabled" (with-temp-buffer (insert "keep") (ignore-errors (atomic-change-group (erase-buffer) (insert "junk") (error "x"))) (buffer-string)))
(T "B2 undo as one step after amalgamation" (with-temp-buffer (buffer-enable-undo) (insert "a") (undo-boundary) (let ((h (prepare-change-group))) (activate-change-group h) (insert "b") (undo-boundary) (insert "c") (undo-amalgamate-change-group h) (accept-change-group h)) (undo-boundary) (let ((inhibit-message t)) (undo)) (buffer-string)))
(T "W window configuration restored; killed buffer not" (let* ((b (generate-new-buffer "bb")) c) (delete-other-windows) (switch-to-buffer b) (split-window) (setq c (current-window-configuration)) (delete-other-windows) (kill-buffer b) (set-window-configuration c) (list 'windows (length (window-list)) 'buffer-live (buffer-live-p b) 'shows (mapcar (lambda (w) (buffer-name (window-buffer w))) (window-list)))))
(T "TH theme: load/disable returns var?" (let ((a (custom-theme-enabled-p 'wombat))) (load-theme 'wombat t) (let ((on custom-enabled-themes)) (disable-theme 'wombat) (list a on custom-enabled-themes))))
```
Output:
```
V1 setq on :set option skips side effect: (7 50)
V2 customize-set-variable leaves marks; plain setq back does not clear: ((9 90 (9)) after-setq-back 5 90 (9))
V3 setopt marks: (8 80 nil)
V4 automatic buffer-local: setq in one buffer; other buffer & default: (local? t default 70 restore-by-setq t by-kill-local nil)
V5 previously unbound needs makunbound: (nil t nil)
V6 saved list mutated in place: (changed 2 3 4)
V6b copy-tree saves it: (1 2 3)
V7 naive restore clobbers a later change: orig
V8 compare-before-restore detects: (conflict B-later)
K1 lookup in child returns inherited: parent-cmd
K2 after set, restoring by set nil vs unset-remove: (set new set-nil nil unset-remove parent-cmd)
K3 restoring inherited value by set shadows parent: parent-cmd
K4 bind over prefix loses submap: (2 restored one)
K5 key under non-prefix errors: (ERR (error "Key sequence C-c x y starts with non-prefix key C-c x"))
F1 defun keeps advice; restore through advice--cd*r + defalias: ((adv new) (adv old))
F2 fset of plain def drops advice: raw
F3 hook already holding function object keeps the old one: (old new)
H1 remove what was added keeps later additions; whole-value restore loses them: (whole (a) targeted (others a))
H2 lambda re-evaluated is removable (equal): nil
TM timer cancel and reactivate: (0 1)
M1 text-mode kills buffer locals; going back does not bring them: (nil 70)
MM delete-selection-mode off/on->back, globals left different: (was nil diff nil)
MM transient-mark-mode off/on->back, globals left different: (was nil diff nil)
MM electric-pair-mode off/on->back, globals left different: (was nil diff (electric-pair-mode-hook))
MM show-paren-mode off/on->back, globals left different: (was t diff (global-minor-modes))
MM global-auto-revert-mode off/on->back, globals left different: (was nil diff nil)
MM save-place-mode off/on->back, globals left different: (was nil diff (find-file-hook find-file-hooks kill-buffer-hook))
MM savehist-mode off/on->back, globals left different: (was nil diff nil)
MM icomplete-mode off/on->back, globals left different: (was nil diff nil)
MM fido-mode off/on->back, globals left different: (was nil diff (icomplete-mode))
MM fido-vertical-mode off/on->back, globals left different: (was nil diff (fido-mode global-minor-modes minibuffer-setup-hook))
MM cua-mode off/on->back, globals left different: (was nil diff (cua--cua-keys-keymap cua--ena-cua-keys-keymap cua--keymap-alist cua--keymaps-initialized cua--prefix-override-keymap cua--prefix-repeat-keymap cua--region-keymap cua-global-keymap delete-selection-save-to-register))
MM global-hl-line-mode off/on->back, globals left different: (was nil diff nil)
MM recentf-mode off/on->back, globals left different: (was nil diff (custom-current-group-alist easy-menu-item-count undo-auto--this-command-amalgamating))
MM winner-mode off/on->back, globals left different: (was nil diff (winner-currents winner-last-frames winner-ring-alist))
MM windmove-mode off/on->back, globals left different: (was t diff (global-minor-modes))
MM tab-bar-mode off/on->back, globals left different: (was nil diff (abbrev-table-name-list after-load-alist cl-struct-cl-structure-object-tags default-frame-alist tab-bar-close-button tab-bar-menu-bar-button tab-bar-new-button))
MM menu-bar-mode off/on->back, globals left different: (was nil diff nil)
MM global-display-line-numbers-mode off/on->back, globals left different: (was nil diff nil)
MM which-key-mode off/on->back, globals left different: (was nil diff (which-key--echo-keystrokes-backup which-key--prefix-help-cmd-backup which-key--timer))
MM xterm-mouse-mode off/on->back, globals left different: (was nil diff (xterm-mouse-mode-called))
MM auto-save-visited-mode off/on->back, globals left different: (was nil diff nil)
MM context-menu-mode off/on->back, globals left different: (was nil diff nil)
MM repeat-mode off/on->back, globals left different: (was nil diff nil)
MM electric-indent-mode off/on->back, globals left different: (was t diff (global-minor-modes))
MM2 icomplete on, then fido on+off: (icomplete-while-fido t after t)
MM3 cua-mode with user's transient-mark-mode off: nil
MM4 minor mode set by variable only: (t nil)
B1 atomic-change-group reverts text on error: "keep"
B1b same with undo disabled: "keep"
B2 undo as one step after amalgamation: "a"
W window configuration restored; killed buffer not: (windows 2 buffer-live nil shows ("*scratch*" "*Messages*"))
TH theme: load/disable returns var?: (nil (wombat) nil)
```

### t4.el
```elisp
;;; -*- lexical-binding: t -*-
(defvar log nil)
(let* ((s (float-time)) (debug-on-event 'sigusr2) (debugger #'ignore) r)
  (start-process "w" nil "sh" "-c" (format "sleep 0.4; kill -USR2 %d" (emacs-pid)))
  (setq r (condition-case nil (let ((inhibit-quit t)) (while (< (- (float-time) s) 3)) 'loop-finished) (quit 'quit)))
  (setq debug-on-next-call nil)
  (setq log (list r (format "%.1f" (- (float-time) s)) 'debug-on-quit debug-on-quit 'inhibit-quit inhibit-quit))
  (setq debug-on-quit nil))
(princ (format "W1 %S\n" log))
(let* ((s (float-time)) (debug-on-event 'sigusr2) (debugger #'ignore) r)
  (start-process "w" nil "sh" "-c" (format "sleep 0.4; kill -USR2 %d" (emacs-pid)))
  (setq r (condition-case nil (progn (call-process "sleep" nil nil nil "2") 'call-process-finished) (quit 'quit)))
  (setq debug-on-next-call nil debug-on-quit nil)
  (princ (format "W2 call-process: %S %.1f\n" r (- (float-time) s))))
```
Output:
```
W1 (nil "0.4" debug-on-quit t inhibit-quit nil)
W2 call-process: nil 2.0
```

### t6.el
```elisp
;;; -*- lexical-binding: t -*-
(defun ck () (when (> (float-time) dl) (signal 'my-deadline nil)))
(defvar dl 0) (define-error 'my-deadline "deadline")
(defun instr (f) (cond ((atom f) f) ((memq (car f) '(quote)) f) ((eq (car f) 'while) `(while (progn (ck) ,(instr (cadr f))) ,@(mapcar #'instr (cddr f)))) ((proper-list-p f) (mapcar #'instr f)) (t f)))
(defun try (form) (setq dl (+ (float-time) 0.3)) (let ((s (float-time))) (list (condition-case e (eval (instr (macroexpand-all form)) t) (my-deadline 'stopped)) (format "%.1f" (- (float-time) s)))))
(princ (format "L1 submitted loop with deadline checks: %S\n" (try '(let ((s (float-time))) (while (< (- (float-time) s) 1.5)) 'ran-to-end))))
(defun other () (let ((s (float-time))) (while (< (- (float-time) s) 1.0)) 'ran-to-end))
(princ (format "L2 loop inside a called function: %S\n" (try '(other))))
(princ (format "L3 unbounded recursion: %S\n" (condition-case e (progn (defun r (n) (1+ (r n))) (r 1)) (error (car e)))))
;; preserve-state wrappers
(princ (format "P1 eval that switches buffer/window/match data leaks unless wrapped: %S\n" (let ((b (current-buffer))) (eval '(set-buffer (get-buffer-create "zz")) t) (prog1 (list 'leaked (not (eq b (current-buffer)))) (set-buffer b)))))
;; output capture
(princ (format "O1 standard-output capture misses message: %S\n" (with-output-to-string (princ "seen") (let ((inhibit-message t)) (message "not seen")))))
;; approval by hash: text same, meaning differs
(defvar tgt 'a) (princ (format "Z same text, state changed between approval and run: %S\n" (let ((txt "(list 'would-change tgt)")) (list (eval (read txt) t) (progn (setq tgt 'b) (eval (read txt) t))))))
(princ (format "Z2 macro redefined between: %S\n" (progn (eval '(defmacro mm () ''harmless) t) (list (eval '(mm) t) (progn (eval '(defmacro mm () ''other) t) (eval '(mm) t))))))
(princ (format "RB1 custom restore: %S\n" (progn (defcustom cc 1 "d" :type 'integer :group 'emacs) (let ((props (mapcar (lambda (p) (cons p (get 'cc p))) '(saved-value customized-value theme-value))) (old (default-value 'cc))) (customize-set-variable 'cc 2) (funcall (or (get 'cc 'custom-set) #'set-default) 'cc old) (dolist (p props) (put 'cc (car p) (cdr p))) (list cc (get 'cc 'customized-value) (get 'cc 'theme-value))))))
```
Output:
```
L1 submitted loop with deadline checks: (stopped "0.3")
L2 loop inside a called function: (ran-to-end "1.0")
L3 unbounded recursion: excessive-lisp-nesting
P1 eval that switches buffer/window/match data leaks unless wrapped: (leaked t)
O1 standard-output capture misses message: "seen"
Z same text, state changed between approval and run: ((would-change a) (would-change b))
Z2 macro redefined between: (harmless other)
RB1 custom restore: (1 nil nil)
```

### t7.el
```elisp
;;; -*- lexical-binding: t -*-
(let ((ok '("ls" "git" "find")) (forb '("sudo" "su" "\\$(" "`"))) (dolist (c '("ls ; rm notes" "ls && rm notes" "ls result"))
 (princ (format "%s => %S\n" c (cond ((not (member (car (split-string c)) ok)) 'refused) ((seq-find (lambda (p) (string-match-p p c)) forb)) (t 'ALLOWED))))))
(princ (format "inhibit-quit rebinding in filter lets C-g work: %S\n" (let (r) (let ((p (make-process :name "x" :command '("echo" "hi") :filter (lambda (_ _) (setq r (condition-case nil (let ((inhibit-quit nil)) (setq quit-flag t) (while t)) (quit 'quit-worked))))))) (dotimes (_ 20) (accept-process-output p 0.02))) r)))
```
Output:
```
ls ; rm notes => ALLOWED
ls && rm notes => ALLOWED
ls result => "su"
inhibit-quit rebinding in filter lets C-g work: quit-worked
```

### t5.el (each form in its own process, 3 s limit, stdin held open)
```elisp
;;; -*- lexical-binding: t -*-
(defconst blocked '(read-string read-from-minibuffer y-or-n-p yes-or-no-p completing-read completing-read-multiple read-char read-char-choice read-key read-event read-number read-passwd read-answer read-multiple-choice map-y-or-n-p))
(let* ((mode (pop command-line-args-left)) (form (car (read-from-string (pop command-line-args-left))))
  (run (lambda () (condition-case e (list 'value (eval form t)) (error e)))))
 (princ (format "%S\n" (if (equal mode "inhibit") (let ((inhibit-interaction t)) (funcall run))
   (progn (dolist (f blocked) (fset f (lambda (&rest _) (error "STUB %s" f)))) (funcall run))))))
```
Call: (sleep 4) | timeout 3 emacs -Q --batch -l t5.el MODE FORM
stub mode: STUB error for y-or-n-p read-string read-char read-event read-minibuffer find-file;
  no output (hung until killed) for read-key-sequence, read-key-sequence-vector, read-char-exclusive, recursive-edit.
inhibit mode: inhibited-interaction for y-or-n-p read-string read-char read-event read-char-exclusive read-minibuffer find-file;
  no output (hung) for read-key-sequence, read-key-sequence-vector, read-key, recursive-edit.
both: (sit-for 0) => t; (kill-buffer) of modified file buffer => t.

### git stash (scratch repositories only)
git stash push -q -u -m cp   (f had an uncommitted line)
  -> f back to "base": the user's line is gone from the tree
agent edits g, creates newfile; git stash pop -> exit 0; f has the user's line; g still "agent edit"; newfile still there
agent edits f instead; git stash pop -> exit 1 "Your local changes to the following files would be overwritten by merge: f"

## Notes on the runs
- W1 was run three times: the loop always ended early (0.4 s in the two t4 runs), but the value differed (quit, or nil), because `debugger` is entered on the next call and its return value can replace the result. t1's W1 shows the simpler outcome (quit). Treat only "the loop stopped" as established.
- t2.el and t5.el prompts in batch read stdin; "hung" means no answer before the 3 s kill.
- web_search asks once per session (efrit-tool-web-search.el:205-226) and approves itself in batch mode; fetch_url asks per fetch, by domain (efrit-tool-fetch-url.el:87-99).
- confirm_action: with custom options the chosen text is still returned as `choice`; only `confirmed` is false.
- No code of Efrit or LispM was executed. Shell-filter, name-scan and stub tests are short re-creations of the technique.
