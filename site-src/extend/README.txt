How you extend your running Emacs with an LLM: the sources of site/extend/index.html

The lesson was made with Visualize 5.0.0, https://github.com/Aaryan1524/Visualize,
commit 7acb74bc8aa800a1290f4f4fcf1f7b352c13e29b, MIT licence, by Aaryan Gajula.
Its player, its fonts and its licence notice are inside the built file.

STATE

A page with a draft badge is a draft: something in it has not been read or looked at
since it was last changed. The build names what. A page without the badge is a
finished build. The build makes one only where evidence.json records that each line
was read against its evidence, and the picture compared with its note, as they stand
now. The rule here is that an agent that did not write the lesson, though it has
mended sentences in it, does both, and that site/extend/ gets only a finished build
that has passed evidence-sources.mjs and check-studio.mjs --evidence. The lesson's
words were made plainer on 28 December 2026, and an agent that had neither written nor
mended them did both on that day, for the trial at commit aa1babc. On 1 January 2027
the first step's narration and one claim were corrected to what TRF-114 says, and the
lines that rest on that claim read again. Nothing else was read anew.

Not done for any version so far: Visualize's review by two independent reviewers.
No person has reviewed the lesson either.

REBUILD

You need Node.js 24 or later, and a clone of Visualize at that commit with its
dependencies (in the clone: npm ci --ignore-scripts). Then, in this folder:

  node --test model.test.mjs
  node evidence.mjs                       writes evidence.json, only after a change
  VISUALIZE=/path/to/Visualize node build.mjs --no-voice --out ../../site/extend/index.html

After a change the build stops and names what has to be read or looked at again.
Build a draft elsewhere with --preview, read and look, and record it with the
clone's scripts/evidence-sources.mjs (--recheck and --picture). Then build again,
and run that script and scripts/check-studio.mjs --evidence on the finished page.

FILES

  build.mjs        the steps, their words, the page, and what is mended in the player
  scene.mjs        what is drawn, and the choices; scene.css its looks
  says.mjs         the sentences that tell how it stands
  model.mjs        what each choice leads to; model.test.mjs its tests
  texts.json       what the harness showed, taken from the trial by texts.mjs
  evidence.mjs     the claims, with the quotations they rest on; writes evidence.json
                   the records quoted are docs/proposals/TRF-24, 63, 87, 89, 92, 94 and 114.txt
  trial/           the harness itself, taken through all 240 ways of the lesson

THE TRIAL

model.test.mjs compares the model with trial/trial.json, which is what the harness
did at commit aa1babc. A script stood in for the model and for the user. To run it
again, with Emacs, bubblewrap and git in PATH (it takes some minutes):

  HARNESS=/path/to/emacs-as-harness sh trial/run.sh && node texts.mjs

Each way gets an empty home in a new folder under TMPDIR. Your own Emacs and its
files are not used.
