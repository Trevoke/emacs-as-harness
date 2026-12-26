How you extend your running Emacs with an LLM: the sources of site/extend/index.html

The lesson was made with Visualize 5.0.0, https://github.com/Aaryan1524/Visualize,
commit 7acb74bc8aa800a1290f4f4fcf1f7b352c13e29b, MIT licence, by Aaryan Gajula.
Its player, its fonts and its licence notice are inside the built file.

STATE

The built page is a draft in Visualize's sense, and says so with a badge. The
quotations in evidence.json were found in their sources by script. Not recorded
in evidence.json: the reading of each line against its evidence, and the
comparison of the finished picture with its note. Visualize builds a finished
page, and runs its last checks and its review, only after both.

REBUILD

You need Node.js 24 or later, and a clone of Visualize at that commit with its
dependencies (in the clone: npm ci --ignore-scripts). Then, in this folder:

  node --test model.test.mjs
  node evidence.mjs                       writes evidence.json, only after a change
  VISUALIZE=/path/to/Visualize node build.mjs --preview --no-voice --out ../../site/extend/index.html

To finish it: look at the draft, record what was read and seen with the clone's
scripts/evidence-sources.mjs (--recheck and --picture), build without --preview,
and go on with Visualize's own checks.

FILES

  build.mjs        the steps, their words, the page, and what is mended in the player
  scene.mjs        what is drawn, and the choices; scene.css its looks
  says.mjs         the sentences that tell how it stands
  model.mjs        what each choice leads to; model.test.mjs its tests
  texts.json       what the harness showed, taken from the trial by texts.mjs
  evidence.mjs     the claims, with the quotations they rest on; writes evidence.json
                   the records quoted are docs/proposals/TRF-24, 63, 87 and 89.txt
  trial/           the harness itself, taken through all 240 ways of the lesson

THE TRIAL

model.test.mjs compares the model with trial/trial.json, which is what the harness
did at commit 8e307eb. A script stood in for the model and for the user. To run it
again, with Emacs, bubblewrap and git in PATH (it takes some minutes):

  HARNESS=/path/to/emacs-as-harness sh trial/run.sh && node texts.mjs

Each way gets an empty home in a new folder under TMPDIR. Your own Emacs and its
files are not used.
