# How this course teaches, and why

The teaching principles behind the lessons of Let's Ruby: what each means
for a lesson here, how strong the evidence is, and where it comes from.
The working rules that follow from them are in
`.claude/skills/lesson-craft/SKILL.md`; this document is the reasoning.

Read it with three cautions. The sources were collected in December 2026
by two research passes; most were read in part (abstract plus the sections
searched for) or through a summarising tool, and the last section lists
what was not read. Almost none of the studies is about a self-paced Ruby
course in a browser, for adults, in five languages: applying them here is
our inference. And nothing here has been measured on this course's own
learners.

Evidence labels: **replicated** (several studies or a review point the
same way), **single study** (one, often small or uncontrolled),
**consensus** (recommended by experienced teachers, no study read),
**practice report** (one project describing what it does). Keys in square
brackets point to the source list.

## The principles

**1. One new thing per step.** Working memory is small, and syntax alone
is a barrier (the Hedy paper cites earlier work: students submit code
with syntax errors in 73 % of cases, the best students in 50 %). *Here:* a step, a prose cell and its demo,
introduces one new element; the first form of a concept is the simplest
that runs; between two demos one aspect changes. A lesson's task needs
about four new items at most, and what neither the task nor the next
lesson needs moves out. Count new *constructs*, not bold terms: a lesson
can have one bold term and a dozen new symbols. Each new element is used
again in the next step and returns in later lessons. *Evidence:*
replicated for cognitive load and syntax as a barrier; Hedy's gradual
ordering is a design rationale with an exploratory evaluation, not shown
to be superior. [TTT] [Hedy20] [Hedy21] [Carp-mem] [Khan]

**2. Punctuation is a step of its own.** In Hedy's user study (39
children, lesson observations and a survey) the level that makes
quotation marks mandatory is where children began to call the language
"picky"; one learner named it as the level where "things started to get
difficult", two named quotes as the hardest thing. A quasi-experimental classroom comparison of a block language with a
text language found the difference in conceptual learning after five
weeks gone after ten further weeks of Java. *Here:*
no block mode. Early lessons use the forms with the least punctuation
(`puts` without parentheses, `3.times do … end` before `each` and `|x|`).
When quotes, parentheses, `do … end` or `|x|` first appear, the step says
what the symbol is for, and the error for the missing or mistyped symbol
must be a good one. The localisation framework reports, from a study of
Chinese learners of Python, that full-width brackets look like `(` and
`)` and lead to confusing errors; that typographic quotes from a phone
keyboard and full-width input in Japanese fail the same way in the first
lesson is our inference, not something a source says. *Evidence:* single
studies. [Hedy20] [Hedy21] [Weintrop] [Local]

**3. A worked example before any problem.** Novices learn more from
studying a complete example than from solving the same problem unaided;
for learners who know the material the effect reverses (15). Writing programs from scratch in a puzzle designer, without a
curriculum, showed no measurable gain in an experiment with 60 novices,
while a tutorial and a debugging game did (all three groups scored low). *Here:* every concept starts as a cell the learner
only runs and reads; no lesson opens with an empty cell and a task; the
task follows the demos it resembles. *Evidence:* replicated (a 2025
meta-analysis, 176 effect sizes from 60 studies: d = 0.505 for high
assistance with low-prior-knowledge learners, d = -0.428 with
high-prior-knowledge learners). [Tetzlaff] [Kalyuga] [Lee15] [Hermans-DI]
[Carp-mem]

**4. Fade the help: run, change, complete, write.** Between the full
example and the empty editor lie steps: change one value, fill one gap in
a complete program, fill several, write it all. PRIMM and
Use-Modify-Create describe the same path, ownership moving from "not
mine" to "mine". *Here:* each demo is followed by one "now change it".
The exercise's starter is the fading tool: in lessons 1 to 6 the learner
completes a starter that holds everything but the lines that practise the
new idea, the given part shrinks from lesson to lesson, and the bonus is
the from-scratch step. *Evidence:* replicated for faded examples in
general; the concrete sequence is consensus. PRIMM rests on one classroom
study with teacher-led discussion; the Use-Modify-Create abstract gives
no numbers; that tracing and writing skills go together is correlational,
and the replication says its data cannot settle the teaching order. [TTT]
[Kalyuga] [PRIMM] [PRIMM-qr] [Fowler] [Lytle] [Exercism]

**5. Predict, then run.** In the physics studies cited, watching a
demonstration did not improve learning unless students committed to a
prediction first. *Here:* before a demo whose result is not obvious the
prose asks "What do you expect?", where it fits with the answers a
beginner might choose ("7, or 12?"). The answer stands below the cell,
never above it or in a comment. A wrong prediction is the interesting
case. *Evidence:* replicated in physics teaching; one classroom study for
PRIMM. Whether predicting alone, with nobody to discuss it with, helps as
much is not established by what was read. [Tips] [PRIMM] [PRIMM-qr]

**6. Say what the machine does, and let learners trace it.** Beginners
build their own model of how a program runs, often a wrong one. It can be
taught as short rules, in stages, including rules that contradict known
misconceptions. *Here:* one sentence where a rule first matters: "Ruby
runs the lines from top to bottom"; "Ruby works out the right side first,
then the name gets the result"; "a name has one value at a time, the old
one is gone". ⏯ Step through shows the values line by line; it is the
course's trace table and belongs where a variable first changes, not only
at the first loop. A loop's explanation unrolls its rounds ("10, 7, 4,
1"). *Evidence:* consensus (the authors claim no experimental
superiority, and warn that only ever showing the simplest code makes
learners infer rules that are too narrow); the benefit of writing values
down comes from one study, read second-hand. [Rules] [TTT] [PRIMM]

**7. Meet the known misconceptions head-on.** Documented beliefs: a
variable keeps its old values, or adds the new one to the old; `y = x`
links the two like spreadsheet cells, or empties `x`; the computer
understands what a name means; `=` states an equality; a `while` loop
stops the instant its condition turns false; methods run where they are
defined. In an experiment with 496 novices a "label" picture of variables
beat a "box" picture on two assignments in a row; the box did better on
single ones. *Here:* after variables are introduced, a predict-then-run
cell assigns twice to one name (replaced, not added), and the lesson
shows that a copy does not follow the original. `=` is read "gets the
value". The `while` demo is traced past the point where the condition
fails. Repetition starts with the literal form: `3.times`. *Evidence:*
replicated that the misconceptions exist; single study for the metaphor.
[BoxLabel] [TTT] [Rules] [AltConc]

**8. Exercises with less typing: put in order, fix the bug.** Parsons
problems (a correct program's lines, scrambled) took learners
significantly less time than fixing code with errors, and by the
preview's account less than writing it, with no statistically
significant difference in learning; a systematic review rates the evidence for learning gains as
good. *Here:* candidates where order or one symbol is the concept
(`if`/`elsif`, a missing quote or `end`). In a plain text cell,
reordering means cut and paste, awkward on a phone, so a completion
starter (4) or a broken cell to repair (13) is usually the cheaper form.
At most one distractor, next to the line it imitates. *Evidence:*
replicated; "same learning" is a null result, so equality is not proven,
and text cells without drag and drop were not covered by what was read.
[Parsons-blog] [Parsons-rev] [Tips]

**9. Label the subgoals of longer examples.** Comments that name the
purpose of a group of lines in general words ("# start value", "#
repeat", "# show the result") help learners see a shared structure.
*Here:* a demo of more than about four lines may carry such labels, the
same words in later demos and hints, in all five languages. *Evidence:*
mixed: a semester-long study (265 students) found better quiz scores and
fewer drop-outs but no significant exam difference, and another study's
abstract says the benefit did not replicate as expected in a
text-programming task. [Tips] [Subgoals]

**10. Come back to things.** Recalling from memory strengthens knowledge
more than rereading, and spread-out practice beats the same practice in
one sitting although it feels slower. *Here:* demos and tasks reuse what
the two or three lessons before taught, without re-explaining it; from
lesson 2 on a lesson may open with one "from memory" prompt about the
lesson before; the end of a lesson may say that coming back tomorrow
works better than finishing everything today. *Evidence:* replicated in
general learning research; hardly any study read is about programming.
[Dunlosky] [TTT] [Hedy20]

**11. Short segments, something to do after each, nothing extra.**
Learner-paced segments, leaving out what is not needed, and explanation
placed next to what it explains each improved learning in Mayer's
experiments; in edX data the median time spent on a video was at most six
minutes whatever its length. *Here:* a prose cell is one short paragraph,
two at most, followed by something to run or change. History, version
notes and asides leave the first lessons. *Evidence:* replicated, but
from short multimedia lessons and video data; the transfer to text and
code is an inference. [Mayer] [Guo14] [fCC] [Khan]

**12. A first success in the first minute, something worth showing in
the first lesson.** *Here:* lesson 1's first cell runs as it is, with one
click, before any explanation; the second step changes one thing; within
the lesson the learner makes something of their own. Examples are things
a person cares about. *Evidence:* consensus and practice reports for the
fast success. Meaningful contexts kept students in courses (replicated
for Media Computation), but the same work rejected the hypothesis that
context improves learning, and a context that was too hard helped
neither: the context does not do the teaching. [Carp-mot] [Malan]
[NNg-onb] [MediaComp] [Tips] [Khan]

**13. Error messages are course content.** Novices spend 13 to 25 % of
their time reading error messages (cited second-hand) and misread their
vocabulary; enhanced messages reduced errors in a controlled study.
*Here:* the errors of the first lessons (a mistyped name, a missing or
typographic quote, a missing `end`, a decimal comma) get an explanation
in the learner's language that uses only words taught by then, shows the
line and names a symbol by word and glyph; Ruby's own message stays one
click away. An early lesson has one error made on purpose: run it, read
the message, repair it. No message blames. *Sources disagree:* the
working-group guidelines recommend offering hints or fixes; Marceau,
Fisler and Krishnamurthi write that "error messages should not propose
solutions": likely fixes do not cover all cases, and students who treat
the tool as an oracle could be led down the wrong path (an argument from
their interviews, not a measured effect; the students they interviewed
asked for proposed corrections). Our rule: name a fix
only when it is certain; with several candidates, show the one the course
taught, or none, never the first of a list. *Evidence:* replicated that
messages matter; consensus on the guidelines. [Becker16] [NWIT] [WG10]
[Marceau] [Lee11] [Hedy21] [TTT]

**14. Checks accept every reasonable answer and say what they saw.**
*Here:* a check tests the result, not the wording, and every reasonable
solution is in the harness. A failed check should say what the cell
showed and what the task asks for. For each early exercise the two or
three likeliest wrong attempts are written down and answered
specifically: the untouched starter, the right output made another way
than the task asks, the known trap. A bare "not quite right" is for the
rest. *Evidence:* consensus and practice reports; an analysis of 30 online
coding tutorials found their feedback immediate but shallow and rarely
personalised; almost half gave none when a learner made a mistake. [KhanFox]
[Carp-prac] [TTT] [KimKo]

**15. Hints in steps, at the learner's choice; less help later.** High
assistance helps beginners and holds back learners who know the material;
the effect is asymmetric, so in doubt more help is the smaller mistake.
In an experiment with crowd workers in a block language, code hints with
text explanations improved the task at hand, but a later task without
hints only when combined with a prompt to explain. *Here:* 💡 goes nudge → shape of the answer →
solution, each written for this task; a failed run that the next hint
does not answer should not use that hint up; the solution comes with
"compare it with yours". Scaffolding is heavy in lessons 1 to 6 and thins
out afterwards; bonus tasks are the stretch. *Evidence:* replicated
(expertise reversal); single study (hints with self-explanation).
[Tetzlaff] [Kalyuga] [Marwan] [Exercism]

**16. Tone: errors are normal, nothing is "easy".** Many students judge
themselves harshly at ordinary moments (a simple error, looking something
up); conversational second-person text improved learning in Mayer's
experiments. *Here:* lessons 1 to 3 say outright that error messages and
looking things up are part of the work. No "just", "simply", "easy",
"obviously" in any language. Praise names what was done; a failed check
is "not yet", with a next step. *Evidence:* replicated for conversational
style; one correlational study for self-assessment; consensus otherwise.
Teaching Tech Together notes growth-mindset research may be oversold.
[Gorson] [Carp-mot] [Carp-exp] [Mayer] [Tips]

**17. The learner's language, all the way down.** *Here:* prose, hints,
check feedback and error explanations exist in all five languages;
English keywords are glossed on first use (`puts`, "put string"); each
language is its own text, without idioms or examples that need one
country, with names from many places. Errors caused by full-width or
typographic characters need their own explanation. *Evidence:* replicated
that language is a barrier (studies cited in the localisation framework;
one observational Scratch study its authors call limited); consensus for
the writing rules. [Local] [Dasgupta] [Guo18] [Carp-eia]

**18. Show goal and progress; expect people to leave at new concepts.**
In logs of an online coding game, levels introducing a concept had higher
abandonment; long time on a level and restarts predicted leaving, time
spent on help predicted staying. *Here:* a step that introduces a concept
is the shortest and best-supported one, with a success before it and an
easy confirmation after. The lesson list shows position and what is done;
nothing is locked; saved work survives a lesson's change where we can
arrange it. *Evidence:* single studies, correlational. [Yan] [Yan-pdf]
[Kizilcec] [NNg-prog] [Hedy21] [KimKo]

**19. Usable by everyone.** *Here:* a keyboard user can enter a code
cell, run it and leave it, and is told how; results, hints and feedback
are announced; meaning never rests on colour or an emoji alone; real
headings; text that can be enlarged. *Evidence:* consensus (WCAG 2.1 SC
2.1.2; a rich text editor in which Tab indents is one of its examples). No study of screen-reader
users in browser coding courses was read. [WCAG] [TTT] [Carp-eia]

## Sources

- [AltConc] <https://static.raspberrypi.org/files/curriculum/quickreads/19-Pedagogy_Summary_Alternative_Conceptions_V3_2023.pdf>
- [Becker16] <https://researchrepository.ucd.ie/rest/bitstreams/22170/retrieve>
- [BoxLabel] <https://www.felienne.com/wp-content/uploads/2018/08/box-label-vars.pdf>
- [Carp-eia] <https://carpentries.github.io/instructor-training/09-eia.html>
- [Carp-exp] <https://carpentries.github.io/instructor-training/04-expertise.html>
- [Carp-mem] <https://carpentries.github.io/instructor-training/05-memory.html>
- [Carp-mot] <https://carpentries.github.io/instructor-training/08-motivation.html>
- [Carp-prac] <https://carpentries.github.io/instructor-training/02-practice-learning.html>
- [Dasgupta] <https://blog.communitydata.science/tag/learning/>
- [Dunlosky] <https://es.aft.org/sites/default/files/dunlosky_0.pdf>
- [Exercism] <https://exercism.org/docs/building/tracks/concept-exercises>
- [fCC] <https://www.freecodecamp.org/news/responsive-web-design-certification-redesigned/>
- [Fowler] <https://par.nsf.gov/servlets/purl/10340072>
- [Gorson] <https://par.nsf.gov/servlets/purl/10215920>
- [Guo14] <https://www.cs.rochester.edu/hci/pubs/pdfs/edX-MOOC-video-production-and-engagement_LAS-2014.pdf>
- [Guo18] <https://pg.ucsd.edu/publications/non-native-english-speakers-learning-programming_CHI-2018.txt> (abstract)
- [Hedy20] <https://www.hedy.org/research/Hedy_A_Gradual_Language_for_Programming_Education_2020.pdf>
- [Hedy21] <https://www.hedy.org/research/Gradual_Programming_in_Hedy_A_First_User_Study_2021.pdf>
- [Hermans-DI] <https://www.felienne.com/archives/6150>
- [Kalyuga] <https://www.uky.edu/~gmswan3/EDC608/Kalyuga2007_Article_ExpertiseReversalEffectAndItsI.pdf>
- [Khan] <https://cs-blog.khanacademy.org/2013/08/>
- [KhanFox] <https://speakerdeck.com/pamelafox/teaching-programming-online-at-khan-academy>
- [KimKo] <https://faculty.washington.edu/ajko/papers/Kim2017CodingTutorialEvaluation.pdf>
- [Kizilcec] <https://web.stanford.edu/~cpiech/bio/papers/deconstructingDisengagement.pdf>
- [Lee11] <https://faculty.washington.edu/ajko/papers/Lee2011Gidget.pdf>
- [Lee15] <https://faculty.washington.edu/ajko/papers/Lee2015EvaluatingGidget.pdf>
- [Local] <https://www.hedy.org/research/A_Framework_for_the_Localization_of_Programming_Languages_2023.pdf>
- [Lytle] <https://par.nsf.gov/biblio/10122993> (abstract)
- [Malan] <https://cs.harvard.edu/malan/publications/fp310-malan.pdf>
- [Marceau] <https://cs.brown.edu/~sk/Publications/Papers/Published/mfk-mind-lang-novice-inter-error-msg/paper.pdf>
- [Marwan] <https://isnap.csc.ncsu.edu/home/public/papers/MarwanICER2019.pdf>
- [Mayer] <https://www.unh.edu/teaching-learning-resource-hub/sites/default/files/media/2023-06/itow-research-based-principles-for-designing-multimedia-instruction-mayer.pdf>
- [MediaComp] <https://carpentries-i18n.github.io/instructor-training/files/papers/guzdial-mediacomp-retrospective-2013.pdf>
- [NNg-onb] <https://www.nngroup.com/articles/mobile-app-onboarding/>
- [NNg-prog] <https://www.nngroup.com/articles/progress-indicators/>
- [NWIT] <https://neverworkintheory.org/2021/09/02/compiler-error-messages-considered-unhelpful.html>
- [Parsons-blog] <https://computinged.wordpress.com/2017/11/17/parsons-problems-have-same-learning-gains-as-writing-or-fixing-code-in-less-time-koli-calling-2017-preview/>
- [Parsons-rev] <https://acris.aalto.fi/ws/portalfiles/portal/131069230/Parsons_Problems_and_Beyond_-_Systematic_Literature_Review_and_Empirical_Study_Designs_.pdf>
- [PRIMM] <https://primmportal.com/>, <https://primmportal.com/research/>
- [PRIMM-qr] <https://static.raspberrypi.org/files/curriculum/quickreads/11-Pedagogy_Summary_PRIMM_V4_2023.pdf>
- [Rules] <https://acris.aalto.fi/ws/portalfiles/portal/76041477/Rules_of_Program_Behavior.pdf>
- [Subgoals] <https://par.nsf.gov/servlets/purl/10171482>
- [Tetzlaff] <https://d-nb.info/1398457086/34>
- [Tips] <https://journals.plos.org/ploscompbiol/article?id=10.1371/journal.pcbi.1006023>
- [TTT] <https://teachtogether.tech/en/index.html>
- [WCAG] <https://www.w3.org/WAI/WCAG21/Understanding/no-keyboard-trap.html>
- [WG10] <https://iticse19-wg10.github.io>
- [Weintrop] <https://www.terpconnect.umd.edu/~weintrop/papers/Weintrop&Wilensky_2019_C&E.pdf>
- [Yan] <https://ar5iv.arxiv.org/html/1707.04291>, [Yan-pdf] <https://faculty.washington.edu/ajko/papers/Yan2017GidgetAbandonment.pdf>

## What was not read

As reported by the two research passes, so that no link above is taken
for more than it is.

- **Not opened** (login wall, HTTP 403/404, no open copy): Morrison,
  Margulieux and Guzdial, ICER 2015 (a search-result abstract only);
  Becker et al. 2019, the working-group report on error messages (its web
  page and a one-page summary only); Sorva 2013 on notional machines and
  Sorva's misconception catalogue; Sentance, Waite and Kallia 2019 on
  PRIMM (the "about 500 learners" figure is from the quick read); Lister,
  Fidge and Teague 2009; the Cambridge Handbook of Computing Education
  Research; Hermans, The Programmer's Brain; Ericson, Margulieux and Rick
  2017 (Guzdial's blog preview only; it gives no sample size); the full
  texts of Lytle et al. 2019, Lee, Ko
  and Kwan 2013, Dasgupta and Hill 2017 and Guo 2018.
- **Read in part** (abstract plus the passages searched for): [Rules],
  [Kalyuga], [Tetzlaff], [Parsons-rev], [MediaComp], [Dunlosky],
  [Marceau], [Gorson], [Fowler], the Hedy papers, [Weintrop], [Kizilcec],
  [Guo14], [Mayer], [KimKo], [Lee11], [Lee15], [Yan-pdf], [Malan],
  [Marwan], [Subgoals] (author manuscript, not the result tables).
- **Read through a summarising fetch tool, not verbatim:** [TTT] (about
  the first 200,000 of 573,000 characters in one pass, other parts in the
  second; its chapters were not all covered) and the web pages
  (Carpentries, Khan Academy, NN/g, W3C, Exercism, freeCodeCamp, [Yan]).
- **Cited second-hand, not opened:** Crouch et al. 2004 and Miller et al.
  2013 (prediction); Karpicke and Roediger 2008, Kang 2016, Rohrer 2015
  (retrieval, spacing); Cunningham et al. 2017 (tracing); Barik et al.
  2017 (time on error messages); Patitsas et al. 2016; Bouvier et al.
  2016; Kohn 2017; Denny, Altadmri and Brown, Stefik (syntax errors);
  Koedinger 2015; Kirschner et al. 2006; any primary study of faded
  worked examples (Renkl, Atkinson).
- Gilsing, Pelay and Hermans 2022 (the Hedy journal paper): one pass
  cites it, the other saw it only in search results; it is not used as a
  source above.
- No source was added here beyond what the two passes reported.
- **Checked again** (2026-12-17). Verbatim, in the PDF's text, searched
  for the passage each claim rests on: [Hedy20], [Hedy21], [Tetzlaff],
  [BoxLabel], [Subgoals] (its abstract), [Guo14], [Marceau], [Lee15],
  [KimKo], [Marwan], [Weintrop], [Local], [Yan-pdf]. Through the
  summarising fetch tool again, not verbatim: [Parsons-blog], [WCAG],
  [Tips]. These statements were reworded to what the sources
  say: the 73 % and 50 % in principle 1; who said "things started to get
  difficult", and that full-width characters are reported for Chinese
  learners, in 2; the meta-analysis's 60 studies and the three groups of
  [Lee15] in 3; fixing versus writing in 8; Marceau, Fisler and
  Krishnamurthi's argument in 13 (they did not measure students following
  a wrong suggestion); the tutorials' feedback in 14; the hint study's
  setting in 15; the WCAG example in 19. Not checked again: the other
  sources, and every number marked second-hand.
