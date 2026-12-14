# Prose that reads well: rules and before/after

The "before" lines are from the first six lessons as they stood when this
skill was written (2026-12), or modelled on them. They are not there to
blame those lessons: they show the move to make when you touch a passage.
`node .claude/skills/lesson-craft/show.js <id> all <cell>` prints one cell
in all five languages.

## The rules

1. **Talk to the learner.** "You", imperative, present tense: "Run the
   cell." Not "the user", not "we will now see", not "one can".
2. **One idea per sentence, the verb early.** Aim at 20 words or fewer in
   en/de/fr/it. Two dashes or a second "and" in a sentence: split it.
3. **Active voice, concrete subject.** "Ruby drops the remainder", not "the
   remainder is dropped".
4. **What the code does, then the name.** The learner has just seen
   something happen; describe that, then give it its word, once, in
   `<strong>`. Never open a lesson with a definition.
5. **One term per concept.** After "string" it is never again "text
   value" or "character chain"; after "cell" never "box" or "field".
   The term list of a language is its cheat sheet and its `ui` strings
   (▶ is "Run", "Ausführen", "実行", "Exécuter", "Esegui").
6. **Only what the next cell or the task needs.** A fact that is merely
   true goes out, or to the lesson where it is used.
7. **No filler, no minimisers.** Cut "by the way", "actually",
   "basically", "of course", and every "simply / just / easy / obviously"
   (`show.js --words` lists them in all five languages). If a step were
   easy for this reader it would not need a sentence.
8. **Errors are news, not blame.** "Ruby says …", "the message names the
   line", never "you made a mistake", "wrong!", "careful!".
9. **A prose cell ends where the learner acts**: on a colon before the
   demo, or on an invitation to change something in the cell above.
10. **Read it aloud once** in the language you wrote. Where you stumble,
    the learner stops reading.

## Before / after (English)

A definition before anything has happened (`variablen`, cell 0):

> A **variable** is a name for a value. You assign it with `=`. Variable
> names are lowercase, with underscores: `favorite_food`, `bacon_strips`.

> Run the cell: it gives the text `"bacon"` the name `food`, and the
> number 3 the name `amount`. A name like this is called a **variable**.

(The naming rules move down to where the learner first invents a name:
right before the task.)

Six symbols before the first example (`wenn`, cell 0):

> With `if` your program makes decisions. Comparisons: `>` greater, `<`
> less, `>=` greater or equal, `<=` less or equal, `==` equal (two equals
> signs!), `!=` not equal. Every `if` block ends with `end`.

> With `if` your program decides. Before you run the cell: `hunger` is 9.
> Which of the two sentences do you expect?

(`>` is read in the cell; `==` and the others come one demo later, in a
cell that prints `true` and `false`.)

Two concepts and an unrelated fact in one sentence (`rechnen`, cell 10):

> In Ruby numbers are **objects**, and objects have **methods**: abilities
> you call with a dot. A few useful ones – and since a number in Ruby may
> grow as large as it needs to, `2 ** 100` is exact down to the last digit:

> A number can do things. You ask it with a dot: `3.7.round` rounds 3.7.
> What stands after the dot is called a **method**. Three more:

(`2 ** 100` gets a cell and a sentence of its own, or goes. "Object" waits
for the lesson that needs the word.)

A minimiser in a task (`hallo`):

> … with `puts` or simply as the value of the last line.

> … with `puts`, or as the value of the last line.

Passive and abstract (`rechnen`, cell 8):

> the remainder is simply dropped

> Ruby drops the remainder

A hint that is the answer (first hint of an exercise):

> Write `5.times do` … `puts "Chunky Bacon!"` … `end`.

> Numbers can count for you: call `times` on 5 and put a single `puts`
> inside the block (`do` … `end`).

(The first is fine as the second step, `hint`. See SKILL.md, "Hints".)

## Each language is written, not translated

Write the English and the German from the idea, then write ja, fr and it
the same way: read the English cell, close it, and say the same thing to a
learner in that language. Same facts, same order of cells, same code
spans; sentence boundaries, idioms and jokes are free.

The same sentence in the five lessons (`hallo`, cell 6), each idiomatic:

- en: Go ahead and change things to see what happens – you can't break anything.
- de: Ändere ruhig etwas und schau, was passiert – kaputt machen kannst du nichts.
- fr: N’hésitez pas à modifier le code pour voir ce qui se passe – vous ne pouvez rien casser.
- it: Cambia pure qualcosa e guarda cosa succede: non puoi rompere niente.
- ja: どんどん書き換えて、何が起きるか見てみてください。壊れるものは何もありません。

What a word-by-word version looks like, so you recognise it:

- de: "Geh voran und ändere Dinge, um zu sehen, was passiert – du kannst nichts brechen."
- fr: "Allez-y et changez des choses pour voir ce qui arrive."
- ja: "先に進んで物事を変更して、何が起こるかを見てください。あなたは何も壊すことができません。"

Per language:

| | address | watch for |
|---|---|---|
| de | du; imperative "Schreib", "Ändere", "Probier" | Swiss spelling: `ss`, never `ß` ("heisst", "gross"). „…“ quotes. Decimal comma in prose ("3,5"), the point only in code. Keep the Ruby word where Rubyists say it (String, Array, Hash, Block), gloss it once: "String (Zeichenkette)". No "man". No noun chains ("die Durchführung der Zuweisung" → "du weist zu"). German has its own code: German names (`alter`, `zahl`, Katze/Fuchs), its own check and solutions. |
| en | you | Contractions are fine ("don't", "you'll"). “…” quotes, a spaced en dash. |
| fr | vous, as the whole course does ("Essayez", "Votre code :") | A space before `:` `;` `!` `?` and inside « … ». Decimal comma in prose. Gloss the English term once: "chaîne de caractères (en anglais *string*)". Code is the English code. |
| it | tu ("Esegui", "Il tuo codice:") | Decimal comma in prose. A colon where English uses a dash. Code is the English code. |
| ja | です・ます体 in prose; a hint is the fox speaking, casual ("書いてみて", "〜だよ") | No "あなた": drop the subject. Full-width ：（）「」, no space between Japanese and `<code>`. Short sentences; one 。 per idea. Terms as Japanese Rubyists write them (文字列, 変数, メソッド, ブロック), Rurima for the docs box where it has the page. `lint_lessons.rb --only=ja` flags plain-form prose, polite hints and English or German left over. |

All five carry the same claim, the same caveat and the same `{{nr:id}}`
references. The label of a task, a bonus and a docs box is fixed per
language - copy it from a neighbouring lesson (`Task:`, `Aufgabe:`,
`課題：`, `Exercice :`, `Esercizio:`).
