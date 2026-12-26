// The one model of the lesson: what the reader chose, in the order it would happen, and how it ends.
// Every choice is a whole number, because the player's controls are numbers.
//   reached  0 you wrote your message, 1 the model gave a text, 2 a separate Emacs loaded it, 3 what follows
//   code     0 the text works, 1 it signals an error as it loads, 2 it signals one only when used
//   also     1: the text redefines save-buffer too
//   before   1: you approved a version of insert-date before
//   answer   0 none yet, 1 you approved, 2 you refused
//   edited   1: you edited the kept file afterwards
//   off      1: you ran emacs-as-harness-toggle-extensions
//   restart  1: you started Emacs again
//   again    1: you had the file loaded as it is now, saw what differs, and agreed
// trial/trial.json holds what the harness itself did in each of these ways. model.test.mjs compares them.
export function simModel(params) {
  const p = params || {};
  const pick = (id, most) => Math.max(0, Math.min(most, Math.round(Number(p[id]) || 0)));
  const reached = pick("reached", 3), code = pick("code", 2), also = pick("also", 1), before = pick("before", 1);
  const asks = reached === 3;
  const answer = asks ? pick("answer", 2) : 0;

  // What loads elsewhere is offered. What does not goes back to the model, and nobody asks you.
  const failed = code === 1 && reached >= 2;
  let tries = reached < 2 ? 0 : failed && asks ? 2 : 1;
  let asked = asks ? 1 : 0;

  // The text kept on disk, and the one you last approved.
  const offered = { version: code === 2 ? "faulty" : before ? "second" : "first", also: also };
  const earlier = before ? { version: "first", also: 0 } : null;
  const approved = answer === 1 ? offered : earlier;
  const edited = approved && answer ? pick("edited", 1) : 0;
  const off = answer ? pick("off", 1) : 0;
  const restart = answer ? pick("restart", 1) : 0;
  const again = edited ? pick("again", 1) : 0;
  const file = edited ? { version: "yours", also: approved.also } : approved;
  if (again) { tries += 1; asked += 1; }

  // A running Emacs keeps what it loaded. A new one loads the file only where it is the approved text.
  const blocked = off ? "off" : edited ? "edited" : "";
  let loaded = restart ? (blocked ? null : approved) : approved;
  if (again) loaded = file;

  const does = { first: "%Y-%m-%d", second: "%d.%m.%Y", yours: "%-d %B %Y", faulty: "error" };
  const said = again ? (restart && (off || edited) ? "loaded" : "loadedOver")
    : restart ? (off || !edited ? "" : "notLoaded")
      : off ? "off"
        : answer === 1 ? (before ? "loadedOver" : "loaded") : "";

  return {
    reached, code, also, before, answer, edited, off, restart, again,
    tries, asked, failed,
    // Where the text is now: with the model, in the separate Emacs, before you, in your Emacs, or nowhere.
    place: reached === 0 ? "none" : reached === 1 ? "model" : reached === 2 ? (failed ? "back" : "trial")
      : answer === 0 ? "you" : answer === 1 || again ? "yours" : "refused",
    gate: !asks ? "closed" : answer === 0 ? "asks" : answer === 1 || again ? "approved" : "refused",
    file: !file ? "none" : edited && !again ? "edited" : "approved",
    loaded: loaded ? loaded.version : "none",
    command: loaded ? does[loaded.version] : "no match",
    save: loaded && loaded.also ? "the Extension's" : "Emacs's",
    // This save-buffer inserts the date first, so where insert-date breaks nothing is saved.
    saves: !(loaded && loaded.also && loaded.version === "faulty"),
    why: loaded ? "" : answer === 2 && !approved ? "refused" : restart ? blocked : "not approved",
    offeredAlso: also, said,
  };
}
