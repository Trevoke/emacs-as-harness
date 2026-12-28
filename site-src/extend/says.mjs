// The sentences of the lesson, apart from the drawing so that the tests can read them.
/** One sentence on how it stands now. */
export function outcome(s) {
  const now = { "no match": "Your Emacs has no such command.", error: "M-x insert-date fails with an error. The test load didn't show that." }[s.command] ?? "M-x insert-date works.", saves = s.save === "Emacs's" ? "" : s.saves ? " Every save now puts the date in the file too." : " Saving a file fails the same way, and nothing is saved.";
  if (s.reached === 0) return s.before ? "Your Emacs has the version you approved before." : now;
  if (s.reached === 1) return "So far the code is only a proposal. " + (s.before ? "Your Emacs still has the version you approved before." : "Nothing is loaded anywhere.");
  if (s.reached === 2) return s.failed ? "It didn't load in the separate Emacs. The model gets the error, and you aren't asked."
    : "It loaded in the separate Emacs without an error. That shows that it loads, not that it does what you want.";
  if (s.answer === 0) return s.failed ? "The first try didn't load, so you weren't asked about it. The second did, so now you are." : s.before ? "You approved a version before, so you see what differs. Nothing changes until you answer." : "It is waiting for you. Nothing changes until you answer.";
  if (s.again) return s.off ? "You agreed to your own edit, so it is loaded now. Extensions are off, so it won't be at the next start." : "You agreed to your own edit, so that is the approved version now. " + now + saves;
  if (s.restart) {
    if (s.why === "off") return "Extensions are off, so nothing was loaded. " + (s.file === "none" ? "" : "The file is still there.");
    if (s.why === "edited") return "The file isn't what you approved, so it wasn't loaded.";
    if (s.why === "refused") return "You refused it, so there is nothing to load. " + now;
    return (s.answer === 2 ? "You refused the new version, so the one before was loaded. " : "It was loaded again, because its file is what you approved. ") + now + saves;
  }
  const later = s.off && s.loaded === "none" ? " Extensions are off from the next start." : s.off ? " You turned extensions off, but what is loaded stays until the next start." : s.edited ? " Your edit changes nothing until the next start." : "";
  if (s.answer === 2) return (s.before ? "Refused: the version before stays." : "Refused: nothing is loaded.") + (later || " The model is told.");
  return "Loaded, with no restart. " + now + saves + later;
}

/** What the harness says in the echo area. */
export const REPLY = {
  loaded: "insert-date is loaded.",
  loadedOver: "insert-date is loaded. Some of the version before may last until Emacs is started again.",
  notLoaded: "insert-date is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you.",
  off: "Extensions are off from the next start of Emacs.",
};
