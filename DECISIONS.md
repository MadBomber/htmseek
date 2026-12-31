# Decisions to reconsider

Each says what, why, and what else was possible. The first part is about this application, which was called PubMed Atlas until 2026-12-27; the rest came with the Atlas from HTM's demo 15. The decisions keep the old name.

## Chosen by the owner

- **Several sources, one collection.** A document that is here already is skipped and linked to both sources.
- **It started as a copy of `htm_pubmed`**, which stays as it was.
- **Everyone may read; managing needs an account.**
- **New articles are imported by themselves**, up to the source's limit for one reading.

## The application

- **The Atlas is a copy, not shared with demo 15.** An improvement here does not reach the demo, nor the other way. Alternative: a gem for both.
- **Two databases:** accounts and jobs in SQLite, the memory with its collections, sources and settings in PostgreSQL. Alternative: everything in PostgreSQL.
- **The pages of the Atlas stay plain JavaScript modules** in `public/`; only the pages that manage something (collections, sources, settings, sign-in) use Hotwire.
- **The whole Memory view needs an account**, also for looking, because looking for cases is slow and its buttons change the memory.
- **Without an account: 5 questions an hour and 20 searches in 5 minutes** for each address, as they keep LM Studio busy. A visitor sees only their own answers and those that were kept.
- **Accounts are made on the command line.** There is no sign-up and no forgotten-password mail.
- **One web process.** Runs of the crew and proposals of the caretakers live in its memory.
- **The robots keep the names they have in HTM ("Atlas Search", "Atlas Crew", "Atlas Reader")** until the last phase of the plan. Memories and searches are stored under them, so another name needs the old rows renamed with it.

## The core and the plugins

- **The core knows nothing of PubMed or medicine.** Sources, enrichers, domains, facets, themes and views come from `plugins/`. A test (`core_words_test.rb`) looks for such words in the core's code.
- **The core's tests also run with made-up plugins only** (`bin/rails htmseek:test:core`), and the pages without any. The quality gate and the CI run it after the whole suite, not beside it, as two runs cannot share a test database. The fixture stays the 43 real articles; without the biomedical plugin its collection gets the tests' domain "ward".
- **A plugin folder may be a link, or lie behind one, and so may a single plugin in a plain folder** (macOS's `/var`, a plugin that is worked on in another checkout). This is about the contract tests only: `lib/htmseek/contracts.rb` is loaded by tests, never by the application, so what was wrong let a plugin's contract test pass that should have failed, and exposed nothing of a running server. `Contracts::Others` decides whether a thread runs a plugin's code by comparing the files of its backtrace with the plugin folders, and both can be named through a link: the folders by `HTMSEEK_PLUGINS` or a caller, and the files too, since `absolute_path` is where the file really is with Ruby alone, and how it was loaded with bootsnap, as `bin/rails test` runs. So a file is a plugin's when its name as reported or where it really is begins with a folder as named or where it really is, and the folders are those given and the folders in them, as each plugin may be a link of its own. That is never less than the comparison of the names as given, which it was before. The beginnings are made once when a block opens (about 150 µs for the four plugins here), a file is resolved when it is first met in a block (about 20 µs); after that a question costs one lookup for each frame, and only a thread that was there before the block is asked at all. What is not there stays as it was named. A folder that names nothing (nil, empty, no path) or the root raises `Contracts::NoFolder` when the block opens: before, nil and "" refused every thread silently. `Plugins.paths` stays unresolved: it only finds and loads, and Ruby loads a file once whichever way it is reached. Known and older, left: a thread whose whole stack has no file (`eval` of a string, a gem's pool thread that was handed `HTM.method(:db)` itself) goes on; a file loaded by a relative name under bootsnap is reported relative, and is resolved from the working directory at the time of the question (issue 69).
- **What the endpoints answer is recorded with all plugins**, so those tests are in `test/plugins/recorded`.
- **Two plugins that describe a vocabulary differently are a warning**, in the log at the start and on the Plugins page. What a collection shows is decided anyway: its domain's description, else its first source's.
- **The documents of the test memory are files, not made by the adoption at each run.** One test holds them against what the adoption makes of the same articles.
- **A test run opens 8 connections to PostgreSQL, everything else 24.** HTM opens its whole pool at once, and four suites at a time came near the server's 100.
- **A plugin's source and enrichers never see the database.** The contract tests (`lib/htmseek/contracts.rb`) refuse them HTM's and the application's, in other threads too, by the drivers themselves, and through a pool or connection that was taken before.
- **A query without HTM's models names its namespace, or is listed with the reason** in `test/htmseek/raw_queries`.

## The import

- **An article is stored first, and read by the models afterwards**, each step as a job of its own. So it is found by its words within seconds, however many wait.
- **One step at a time**, so that LM Studio stays usable for questions. Alternative: a higher `htm_threads` in the settings. Several jobs may work on one memory at once, as each step is stamped on its own and HTM locks what they share.
- **How far an article is, is worked out from its steps** and not kept in a column, which could be wrong after a crash.
- **What no model answered for is tried again on three days, then left to a person,** as a text that is too long for a model looks the same as a model that is away.
- **An article is done without its enrichers' answers**, as MeSH headings may take weeks. One that failed does count.
- **While a model does not answer, nothing new is begun:** each job is tried six times only, and thousands of articles would use up their tries for nothing.
- **The jobs run in threads, not forks**, as a fork with open PostgreSQL connections crashes on macOS.
- **Propositions take the article's tags.** Tags of their own would be one more model call for each.
- **The pages show a new article when it is stored and when its last step is done**, not after each step, and every five seconds at most, because topics and layout are worked out anew each time.
- **What becomes of a changed or deleted document is a setting of its source**: a new version beside the old one or in its place, and kept or forgotten.
- **The limit is for a reading, not a day:** "Read now" takes the next batch.

## Overview

- **The waist of every chromosome is one shared date**, the year start that splits the articles most evenly (now January 2022), so arms can be compared. Alternative: each topic's own middle.
- **Both chromosomes of a pair have the same bands**; only the probe spots differ (left: the text names it, right: MeSH lists it). Alternative: entities on the left, MeSH headings on the right.
- **The six probes are the most common subjects found in both text and MeSH**, which lets in a dull one ("brain"). Alternative: a list chosen by hand.
- **The questions to ask come from fixed patterns, not from a model.** They are instant and always answerable, but plainer.

## Graph

- **The robot's lines are off at first.** All 4,098 come from one point and hide the rest; the old page shows them.
- **Paths go the "most telling" way**, around hubs such as Down syndrome. "Fewest steps" is one click away. Some chains still pass through broad MeSH tags such as "child preschool".
- **Isolating two steps stops at points with more than 60 lines** (`HUB` in `views/graph.js`); without it the neighbourhood is three times as large.
- **Lines between topics have 30% of the strength of others**, which makes the topics stand out.
- **On a phone the drawer covers the graph.** Alternative: a drawer of half the height.

## Moving about

- **What is open and what is lit is not in the address.** A reload in the same tab brings both back, but a copied link does not carry them, and the back button does not close the drawer.
- **A question on the Overview, or "Ask about it", starts the crew at once**, without asking you again.

## Search and the drawer

- **"Only this MeSH branch" filters after the search.** HTM's `recall` can prefer tags but not require them, so the app reads the first 100 results and drops the rest; all 100 may count as accessed. Better: a tag filter in HTM itself.
- **"Propositions only" is `status: extracted`**, which is exactly the propositions today. Better: a filter for them in HTM.
- **Hybrid search takes 4 to 21 seconds**, because HTM asks the tag model about the question first. The page shows words and meaning at once and hybrid when it comes.
- **Two robots search ("Atlas Search", "Atlas Hybrid Search")**, so that a slow hybrid search does not hold up the next question.
- **Similar articles** combine close text and rare shared entities; an entity in more than a quarter of the articles does not count.

- **Authors are not entities.** They are looked up in the names and affiliations kept with each article, so they do not crowd the graph. Alternative: entities of a type "person" in HTM.
- **An institution is whatever has the words you typed**, as PubMed has no list of institutions. Alternative: matching the affiliations with ROR, the registry of research organizations.
- **Mail addresses are taken out of the affiliations** before they are stored.

## Charts

- **MeSH is an icicle, not a sunburst**, because its labels stay readable. A heading's height is its share among its neighbours; the number and the brightness carry the true count.
- **Down syndrome is left out of the ring of entities**: 92 articles name it, so it would join everything.
- **The entity-type filter also filters the articles**, so that all charts show the same set.
- **Teams of authors instead of a co-author network**: 120 of the 174 articles share no author with another.
- **The map of meaning keeps about half of each article's nearest neighbours** (PCA, then t-SNE, written in Ruby); the page says so. It takes about 4 seconds on the first visit after a start.

## Memory

- **A robot proposes; only you apply.** "Ask the robot" runs the real team's prompt and tools on one case, inside a database transaction that is rolled back. "Apply" says what changes and whether it can be undone, and refuses if a memory changed meanwhile.
- **The robot is also asked for its reason**, because HTM's merge tools have no field for one. That adds a sentence to the team's own prompt.
- **The counts are of cases that need a decision.** `HTM::Robots.status` counts every memory not yet looked at.
- **"Agree and close the case" does not ask again**, as it changes no content.
- **A merge of memories can be undone in part only**: the retired memory comes back, but the kept one keeps its new wording and what it took over. A merge of tags cannot be undone. A merge of entities can, and its case then stays closed.
- **The two caretakers that compare all memories stop after 20,000 of them or 180 seconds**, and the page says so. The next look goes on with the rest. How far it came is kept in the process only, so that a look writes nothing to the memories; after a restart it begins with the newest again.
- **A collection whose domain's plugin is missing is read as General** until the plugin is back. Nothing it holds is read again, and what comes in meanwhile gets the general kinds of names.
- **Proposals and the undo list are lost on a restart**; they are kept in the process only.

## Found in HTM on the way, not changed

- **Most of the contradiction detector's cases may be noise**: at its distance of 0.25 it takes in 80% of these memories, about nine hours of model time. A lower `max_distance` would help.
- **The tag curator finds no pair between your own tags and MeSH**, because it compares whole paths; 235 of the 464 own tags end in the name of a MeSH term.
- **412 of the 893 entities match exactly one record of the imported authorities, but none has an identifier**: they were stored before the import.
- **Day-first dates lose their day**: "3 February 2025" is understood as 2025-02-01.
- **The tag curator's prompt still asks for singular tags**, although HTM no longer makes them singular.

## Knowledge

- **The relations are read from the wording by rules, without a model.** Of 103 that the building agent read by hand, 89 were right; most of the others had the direction reversed. Alternative: let a model judge the doubtful ones.
- **The relations are not stored in HTM**, which has no table for them; they are worked out when the view is first opened.
- **A lead must join two topics.** Without that rule there were 60, nearly all from one topic's own vocabulary; now there are about 16. What joins them is in at most eight articles.
- **Pairs tied to nothing else are hidden in the graph** until you press the button for them.
- **The matrix opens on chemicals and diseases**; genes and diseases come down to one column, Down syndrome.

## Ask

- **An answer takes about 78 seconds** (27 to 133 over 20 questions), because every claim is checked by itself. You see the answer being written well before that; the checking follows. Alternative: check several claims at once, which is faster but puts more load on LM Studio.
- **Only the skeptic thinks.** For the other robots thinking is switched off by putting an empty thought in Qwen's mouth, as LM Studio's own switches did nothing. The skeptic reads each claim against whole abstracts and must copy the words that prove it; Ruby then looks whether those words are really there.
- **How far to trust it:** in the last run of 15 questions, 52 statements were shown as supported and all 52 were. The agent that built the crew did that reading itself, and changed three small things afterwards. Five other questions, read afterwards by the main session: 22 of 22 right. Before this round it was 18 of 22.
- **Measured again after the domains came (step 2.5), with 471 articles instead of 174.** The same 15 questions before and after that step; the building agent read every statement that was shown as supported against the whole abstracts:

  | | Shown as supported | Really supported | Shown in a second run |
  |---|---|---|---|
  | Before the step | 63 | 63 | 59 |
  | After it | 57 | 56 | 57 |

  The wrong one says that it "remains unknown" whether weight programs work as well with Down syndrome; the study it cites found that they may. The step is not the cause. When the model's replies are recorded and played back, both versions send it the same requests to the letter and show the same answers, and the version before accepts the same wrong sentence, three times out of three. The robots do not write the same twice, which is also why the counts differ. The weak place is old: HTM took "it is unknown" from the first lines of an abstract, and the skeptic does not hold it against the last ones.
- **Measured again after the crew was confined to the search (step 4.5).** The same 15 questions of the whole collection, twice; the building agent read every statement that was shown as supported, in both runs, against the whole abstracts. Counted by the rule that is written down below, from the saved answers:

  | | Shown as supported | Right | Weak |
  |---|---|---|---|
  | First run | 63 | 61 | 16 |
  | Second run | 65 | 64 | 19 |
  | Together | 128 | 125 | 35 |

  That is 125 of 128 (98 %). The three wrong ones: that too much of the precursor protein is itself "a major upstream pathway" to Alzheimer's (the abstract says that of the amyloid made from it); that vitamin E "produced deterioration" (both groups got worse, with no difference); and that amyloid and tau were "assessed with" a tracer that shows tau only. Before there was a rule, 126 were counted as right. An answer took 92 and 90 seconds on average, while tests ran beside it. Two questions were also asked of the 40 articles that match "leukemia": all that was found, cited and counted was among the 40. Asked there about exercise, the crew says that the memory does not answer it.
- **Measured on narrowed searches (step 4.5).** Five questions, twice. The numbers are statements that were shown as supported, how many of them were right, and how many of the right ones were weak:

  | Narrowed by | Articles | First run | Right | Weak | Second run | Right | Weak |
  |---|---|---|---|---|---|---|---|
  | words: exercise | 38 | 4 | 4 | 1 | 11 | 11 | 1 |
  | a term: Prenatal Diagnosis | 29 | 6 | 6 | 2 | 4 | 4 | 1 |
  | a name: Alzheimer's disease | 27 | 5 | 4 | 2 | 5 | 5 | 2 |
  | years: 2010 to 2019 | 118 | 6 | 5 | 3 | 6 | 3 | 3 |
  | an author: Lauren T Ptomey | 9 | 7 | 7 | 0 | 4 | 4 | 1 |
  | Together | | 28 | 26 | 8 | 30 | 27 | 8 |

  That is 53 of 58 (91 %). All evidence, all cited articles and all that the two charts counted were inside the search, every time. No author has 20 articles here; this one has the most.

  How it was counted, by the building agent alone, against the whole abstracts:

  - **Shown as supported:** the skeptic's verdict is "supported" or "corrected". "Partly" does not count, nor does "The memory does not answer this".
  - **Wrong:** a part of the statement is not in the abstracts it cites or contradicts them, or the rest of the same answer does. Also wrong: it tells of an effect, and leaves out that the analysis of all patients found none.
  - **Weak:** all of it is right, but it says only that something was tested and not what came of it, or leaves out a result or a limit that a reader would want.

  The five wrong ones: that "two treatments have been tested", where the same answer names a third; that a pilot study "was designed to test" prevention, when it tested whether such a trial can be done; and three times that leucovorin helped. That trial found nothing among all 113 patients, and an effect only among the 87 that its protocol was kept for. Two of the three repeat the authors' own conclusion, "at least in some subgroups".

  This was first counted as 56 of 58, with leucovorin as right. With only the statement about the per-protocol analysis as wrong it is 55.
- **The same five questions of the whole collection, twice (step 4.5).** The 15 questions above are others, so they say little about what narrowing does. Counted by the same rule, by the same agent:

  | Question about | First run | Right | Weak | Second run | Right | Weak |
  |---|---|---|---|---|---|---|
  | what exercise changes | 4 | 4 | 0 | 9 | 9 | 2 |
  | cell-free DNA screening | 4 | 4 | 0 | 9 | 9 | 1 |
  | treatments against Alzheimer's | 8 | 8 | 5 | 7 | 7 | 6 |
  | drugs for cognition | 5 | 4 | 3 | 9 | 9 | 6 |
  | weight loss and activity programs | 3 | 3 | 2 | 4 | 4 | 2 |
  | Together | 24 | 23 | 10 | 38 | 38 | 17 |

  | | Shown | Right | Weak | Right and not weak |
  |---|---|---|---|---|
  | The five questions, whole collection | 62 | 61 (98 %) | 27 | 34 (55 %) |
  | The five questions, narrowed | 58 | 53 (91 %) | 16 | 37 (64 %) |
  | The 15 questions, whole collection | 128 | 125 (98 %) | 35 | 90 (70 %) |

  | Kind of wrong | 15 questions, whole | Five, whole | Five, narrowed |
  |---|---|---|---|
  | leaves out that nothing was found | 0 | 1 | 3 |
  | overstates what a study was for | 0 | 0 | 1 |
  | counts wrongly | 0 | 0 | 1 |
  | says something of the wrong thing | 3 | 0 | 0 |
  | from outside the search | 0 | 0 | 0 |

  The one wrong statement: that memantine "improved one secondary measure", without a word on the two primary ones, where it did nothing.

  **This does not show that narrowing makes answers worse, or better.** Narrowed answers had more wrong statements, answers from the whole collection more weak ones.

  - The numbers are small. A difference of 1 in 62 to 5 in 58 can be chance (Fisher's exact test: p = 0.11, and it takes the statements as independent, which those of one answer are not).
  - One article (5278, leucovorin) makes three of the five wrong ones. From the whole collection the five questions never led to it. The pages were also written by different versions of the program.
  - Of the 128 statements, 21 only repeat what a chart counted, and those are hard to get wrong. Without them it is 104 of 107.
  - One reader counted, the agent that built it. A few calls between right, weak and wrong are close.

  Asked straight out whether leucovorin improves development, twice of the whole collection, the crew found article 5278 and told both of its results. All 7 statements that were shown were right.
- **The skeptic can let a selective reading through (found in step 4.5; a proposal, nothing is changed).** It had the whole abstract of article 5278 before it, with "did not show a positive effect", and three times it accepted that leucovorin helped. Its prompt forbids that: "A claim is not supported in full if it leaves out something that changes what the source found: … or a result that was not significant." Two ways were tried outside the program, on the three wrong statements, three times each (once at temperature 0, twice at 0.4), and once on 13 right ones:

  | | Wrong ones caught, for this reason | At temperature 0 | Right ones stopped |
  |---|---|---|---|
  | The prompt as it is | 0 of 9 | 0 of 3 | 0 of 13 |
  | One more line in the prompt | 2 of 9 | 0 of 3 | 0 of 13 |
  | A narrow question of its own | 9 of 9 | 3 of 3 | 0 of 13 |

  The line: "When the source gives one result for all who took part and another for some of them, the claim must tell the one for all too: "it helped" is not supported in full when it helped only some and no effect was found among all."

  The question: "Does the source say that there was no effect among all who took part, for the very thing that the claim calls an effect? And does the claim say so, too?" The skeptic copies the words that say it. A program stops the claim only if they are really in the source and the claim leaves them out.

  The proposal is to ask this question of each claim that holds. It costs one more call for each, about 7 seconds on average here. The three wrong statements are all of one article, and the question was written with that article in mind, so it should be tried on others first.
- **A remark of the skeptic can be shown as a statement (found in step 4.5, repaired twice).** Once in these runs its line "fixed" held no sentence but "— (claim matches source: …)", and the page showed that as the corrected statement. The skeptic approves of its own remark when it is asked again, so a program decides (`Crew::Remark`), by shape first and by words second. Where it errs, it drops a correction: the claim then keeps its own words and the skeptic's verdict, which is the lesser fault.
  - **What is in brackets is no part of the sentence.** Round, square or curly, of any depth; a bracket that is not closed goes on to the end. A line with brackets and fewer than two words outside of them is a remark.
  - **A bracket that closes without having opened**, after another bracket, began before the first word: "— (… p < 0.05) and all of this is well put)" is from a model that lost count, and a remark. After one letter or a number it is the mark of a list, "a) strength and 2) balance", and with no bracket before it it is a slip, "… versus control, p < 0.05)": those are sentences.
  - **The claim's own words with other brackets are a remark, unless the brackets bring a number that the claim has not.** "(as the source says)" behind the claim is a remark. "(31 articles)" for "(34 articles)", another HR, CI, n or p, or "(n = 12)" where the claim had none, is what the skeptic puts right most often, and a reader should see it: the sentence is checked again, and a number that no source has stays a flaw (`Judgement#on`). "(in children)" for "(in adults)" brings no number and is dropped, though it may be a true correction; by its shape it is the same as a remark.
  - **"Leukemia responds (in 12 of 20 patients)" stays a correction**, though most of it is in brackets: two words outside of them are enough. Four were not asked for, as "(1) Exercise improves strength" has three.
  - **Few words make a remark, and they are narrow.** A line or a bracket that opens with "the claim matches / is supported / is correct / stands / holds", "no change needed", "nothing to fix", "already correct", "leave it as it is", "matches the source", or is "as written" and no more; and "claim matches …" or "matches the source" anywhere. "Claim", "note", "as stated" and "original" alone make none: "The claim that exercise helps was not tested in this trial", "Note: only 12 of 20 patients responded" and "The biosimilar matched the original drug" are sentences. A model can write a remark that is not on this list, and then it is shown.
  - **The strict reader of the opening is read by the same rule**: "fixed | no change needed, the sentence is fine" after "verdict | wrong" is nothing, as it is for the skeptic.
  - **Pages that were written before are shown as they are stored.** Mending them when they are read was tried and taken out: a page does not say which verdict a claim had before it was corrected, and a mistake of the rule would have put a claim that had failed back on show. None of the 29 pages that were looked at holds a remark.
  - **Keeping an answer, or letting it go, writes `kept` onto the page as it is stored** (`Pages#note`). Before, the page as it was read was written back, and a page from before the verdicts counted lost them and its Markdown for good.
  - **Not changed:** what the skeptic writes when it has nothing to say (`Reading::EMPTY`) is matched at the beginning of the line only, so "No change in leukemia was found" and "None of the 113 patients improved" are no corrections either, now for the strict reader too. That errs to the safe side.
- **The skeptic is now sometimes too strict**: it can remove a true opening, so that an answer starts with a bullet, and some sentences it corrects read stiffly.
- **"The memory does not answer this" is a normal answer**, followed by what comes nearest.
- **The question's tags are matched by name in Ruby**, because HTM asks a model for them at 5 to 7 seconds a search. Better: an option in HTM's `recall`.
- **Only answers you keep become memories** (the collection's namespace for answers, status inferred). They name their articles in their metadata, not as evidence links, as HTM keeps namespaces apart. All answers are JSON files in `storage/htmseek`.
- **One model call at a time**; `HTMSEEK_PARALLEL=2` to 4 allows more.
- **Local model only**: `qwen4-35b-a3b-mlx` through LM Studio; `HTMSEEK_MODEL` names another.

## Step 5.1

The page Jobs, and what earlier steps had left for it.

- **HTMseek writes down each run of a job itself** (table `htmseek_runs`, 8 days). Solid Queue forgets when a job began, takes one that is tried again for finished, and clears after a day. The minute's task is left out unless it fails. Alternative: Mission Control, a gem of its own, whose "Retry" would leave the document's end untold and whose "Pause" is undone within a minute.
- **An import job counts as failed when one of its documents failed**, although it stored the others.
- **The time of a job with several things to do is shared among them**, so that the median of a step is for one memory or document.
- **Hours and days begin by the clock of the web server.** They are cut in Ruby, not in PostgreSQL, whose time zone may be another.
- **What a person holds stays held** until an administrator lets it go on, whatever the jobs or the models do, and over restarts. Nothing new is stored meanwhile either.
- **The crew and the caretakers' robots refuse while a person holds the work**, but finish what they began. The page names who holds it only to those who have signed in.
- **A lost job is asked for three times more, then its step fails.** Lost jobs are counted apart from models that did not answer, so that neither uses up the other's tries. Somebody who kills the jobs on four days in a row at the same step sees it as failed and has to run it again.
- **Propositions that no robot can own fail at once and say so.** HTM puts no job into the queue for them, so they would have counted as lost. A try is counted only for a job that got into the queue.
- **A job that is tried again goes into the queue even when PostgreSQL is away**, although its document cannot be marked as waited for then.
- **Everybody who has signed in may run a failed step again; only an administrator may hold the work or discard a job.**
- **To run a failed reading again reads its source anew**, as a reading that failed is over.
- **"Tasks" says when the queue took them, or when they last ended**, as Solid Queue forgets the first after a day.

What had been left for Phase 5:

| Left over | Now |
|---|---|
| The levels were asked three times for a page | once, in one statement |
| `NOT IN` the propositions | `NOT EXISTS`, for each memory. The same in HTM (`Node.not_extracted_propositions`, `StepFailures.without`) is for HTM to change |
| The sweep's lists of all memories | slices of 500 documents, and no longer list |
| The queue was read once for all collections | again for each |
| Kept answers whose embedding was lost | the sweep asks for them after an hour, and Jobs shows them |
| Failed jobs that stay in Solid Queue | go once their step failed no more |
| A failure that shows after a document is restored | is cleared when it came after the document was forgotten |
| A document that was forgotten and restored while its relations were looked for | they are looked for again |
| The end of steps that caretakers ask for was not told | is told for every step, whoever asks |
| Lost jobs without a limit | three more tries |
| Failed relations that migration 00051 took for done | migration 00070 |
| A pause has to hold the queue | `ImportQueue.hold_for` |

**Declined:** to keep how far the caretakers came over a restart, as it matters above 20,000 memories only and costs time, not data; and to make the map of meaning faster, as step 4.3 takes it out of the page.

## Step 5.2: Collections, Sources, Plugins

- **Opening a collection to visitors is a second page**, not a dialog of the browser, so that it asks only when a private one becomes public and works without a script. Making a new one public does not ask: it has no documents yet.
- **A collection whose domain's plugin is missing can be renamed.** The domain is checked when it is chosen, not on every change.
- **The domain and public/private beside the switch have their own small style sheet**, linked by the switch itself, as the page of a collection does not load the styles of the Rails pages. They are hidden on a phone.
- **On a narrow screen the list of collections has a "New collection" button** instead of the form beside it.
- **On the Plugins page each thing is told once.** Facets, views, vocabularies, settings and tables of a plugin are on the card of its first source, else its first extension, else its first domain. Those of the core are under "Also installed", as they belong to no domain.
- **A source's card says the plugin's own choices for changed and deleted documents**, "unless set otherwise": what the installation chose is on the Settings page, which the card links.
- **The Sources page reads each settings section once**, not once for each source.

## Step 4.5: Ask

- **One place decides what the crew may see** (`Crew::Reach`). Every tool reads through it, and it adds a condition to HTM's own SQL: only memories of these documents. That holds for the parts of a document and its propositions, which do not name the document themselves. Alternative: filter what HTM found, which would lose results when few documents match.
- **An empty search is the whole collection, however large.** Of a search that narrows, the crew reads at most 1,000 documents, as every view does. The page says which ones, such as "the 1,000 newest of the 1,200", and "at least" where the search stopped counting.
- **Of two documents with the same text the crew cites the first**, as the search finds only that one.
- **A kept answer is shown only if all it rests on is among the documents asked about.** 50 kept answers are looked at, as most may not hold, and they are searched anew each time: one that was forgotten in another process would come back for five minutes. A question that asks more about an answer is given that answer under the same rule, and otherwise only the question before, as the visitor wrote it.
- **An answer that rests on a chart holds for the same search only.** A chart counts all documents that were asked about, so its numbers are wrong for fewer and for more of them. They are also wrong once the collection has changed, so such an answer holds only at the revision it was asked at. A digest of the documents would hold longer, but would not notice names that are found later in the same documents. A kept answer whose question the planner put in other words holds for the same search, too, at any revision. A kept answer now says what it was asked of. One from before counts as asked of the whole collection, and appears only there; its page says whether it cites a chart.
- **Names that occur together are counted in the documents asked about**, no longer by HTM, which knows only the whole collection.
- **The answer that is read is in the address** (`r=`), beside the search it was asked with. Opening an earlier answer brings its search back. Another search starts with an empty form, and a crew at work goes on.
- **The old addresses lead to the tab.** `#/ask?q=` still asks at once, of the whole collection.
- **A question counts for a visitor twice:** as a question, and as something that asks a model, with the searches by meaning.
- **Whose question it is stands in a cookie of its own**, encrypted, and sent only when a question was accepted. In the session it could get lost: every request that looks into the session sends it back, and one that ended just after a question took away whose it was. Visitors lose sight of the questions they asked before this change. At most 80 are remembered, as a cookie has 4,096 bytes; where more than 80 were set, the default of 20 counts. A question that cannot be noted is stopped.
- **"What treats …?" is offered for the names that the most documents have**, up to three for each form of question, the forms in turn. The domain's own examples are offered only for the whole collection.


## Step 4.1: the query, the result set and the search page

### How long a search takes

Measured on 28 December 2026 with `script/narrowing_times.rb`: 4,000 made-up documents in 42,000 pieces of about 1,000 characters (HTM cuts at 1,024), 400 terms and 3,000 names, in a database of its own on the M2 Max. Each figure is the middle of 7 runs of all that `api/results` does, with HTM's own answers forgotten in between, and no model. Other work kept the machine busy (load 9 to 18), so these are rather too high.

| Query | Documents | ms | The same again, ms |
|---|---|---|---|
| a word that every document has | 4,000 | **1,984** | 40 |
| a common word | 3,861 | **949** | 40 |
| a term | 2,211 | **834** | 35 |
| only these 100 documents | 100 | **611** | 28 |
| years | 1,002 | 524 | 35 |
| a name | 3,743 | 482 | 36 |
| a word, a term and years | 523 | 473 | 40 |
| a usual word (the same, oldest first) | 1,626 | 276 (274) | 38 (37) |
| a room | 281 | 268 | 35 |
| a keyword | 318 | 256 | 34 |
| a word, a room and years | 70 | 206 | 41 |
| like one document | 50 | 151 | 119 |
| two words | 613 | 131 | 43 |
| a rare word | 194 | 78 | 37 |
| nothing | 4,000 | 41; the first time after a change 1,205 | 39 |

The design wanted 600 ms at this size. **The four that take longer were accepted for this step**, as the owner's collection has 471 documents and one answer for the whole page is worth more than the difference. The causes:

- **Words that most pieces have:** HTM works out the text index and the rank of each match when it is asked. With pieces of 1,900 characters the first line took 6.7 s.
- **A filter that leaves very much:** each of the counts goes through all matches again. The names and their types take the most.
- **A list of documents:** HTM writes two conditions for each. Its index does not know under which key a value stands, so low numbers, which are also those of pieces and sources, are slower still.

**For the owner:** an HTM issue for a stored text index (a tsvector column with GIN) and one for conditions on a list of ids would remove most of it.

The first empty query after a change stays at about 1 second. It is one question to HTM that counts everything, already shared by all who wait for it, so there was no cheap way to make it faster.

### The query

- **What an address may hold is strict on the server and lenient in the browser.** The server answers 400 to what it cannot read; the page leaves that part out and says so. A second `like` replaces the first.
- **A page number has up to 6 digits, a document's number up to 18.** A search has at most 20 filters and 4,000 bytes.
- **Whether a document has a date is noted in its memory** (`dated`), as HTM has a time for everything. A search by years finds only those that have one.
- **HTM counts by the document that a memory names, so that is always one that is there** and has the memory in its current text (`Memory::Holding`). A memory gets the name when its version becomes the current one: what an import that broke off left behind is not counted. When a document is forgotten or removed, a memory that another one shares goes to that one, with its facets, date and terms, and comes back when the first is restored.
- **Of two documents with the same text a search finds the first only.** They are one memory, which can name one document. The second is not found by its own source, year or facets, and its terms find the first. A source that has only the second shows 1 document, and its link finds none. The list of sources says how many are "found as another with the same text". The owner's collection has one such pair.
- **Nothing that was said of a document stays on a memory that it has no more**: neither its facets, date and terms, nor what the old application wrote there, such as `affiliations`. These are of the document, not of the text. The adoption copies them into the document, so `htmseek:adopt` has to be run before something is forgotten in a collection that an earlier version took over. Only what HTM wrote stays. Terms are deleted for good, as HTM would bring them back with the memory.
- **What earlier versions left behind is put right as far as it can be known.** They marked the link to a lost term as deleted, and HTM brings all links back with a memory. `htmseek:database` deletes those links. HTM marks links only together with their memory, at the same time, so one with another time was marked by HTMseek. A document that was removed for good left its terms in two places. On a forgotten memory they do no harm unless the same text is imported again; `htmseek:database` says how many such memories there are. On the memory of a living document with the same text they can be told from no other tag, and stay.
- **A term that is taken away goes also when HTM's own tag step had found it**, as both are one link. HTM's note that the memory was tagged stays, so it does not look again.
- **Older memories are brought in line by a step that can be repeated** (`Memory::Settling`), not by a migration: those of the old application become documents only after the migrations. `htmseek:database` does it for all collections, and `htmseek:adopt` for its own. When all is in line it writes nothing. With 42,000 memories it takes 0.3 s to see that. To write them takes about 10 ms each, as HTM's indexes are written too; 200 are done at a time, and HTM's lock was held for 2.1 s at most. It compares all that the core writes: the document, piece, kind, sources, and the date. It does not compare facets and terms, which are written in one change with the document. Never use the number 00060 for a migration: some test databases have it as done from this step's first version.
- **Of what a search of everything is asked, only the first question is kept.** The others name what a visitor asks for, without end.

### The answer

- **Every group of counts carries `of`**, with which `api/values` gives all of its values. Groups of terms have a `label`, as the others do.
- **Free tags are not counted** among the terms, only those of a vocabulary.
- **Without words the newest come first**, and "Best first" is not offered.
- **When the model does not answer, the words alone do**, and the page says so. Such an answer is not kept.
- **What is close in meaning counts as a search that asks a model**, with the visitors' limit for those. Past it the page says that the list is missing.
- **An unknown type of name gives an empty list, an unknown facet or vocabulary a 404**, because types of names are open and the others are declared.

### The page

- **A plugin's search panel that cannot follow the query is a link below the column**, to its page at `#/compare`. One whose script exports `update` is drawn there.
- **Esc with the drawer closed puts out the light in the old views**, since the label with its × is gone. It goes with them.
- **While an answer is on its way its number says "Searching…"**, the counts are hidden and the former results fade. An answer that was overtaken is never drawn.
- **The search does not wait for the whole collection to be read**, as the other views do. With 4,000 documents that took two minutes after a start.
- **"Only these" in the drawer takes up to 100 documents**; with more there is no button.
- **The web server and the jobs note their time zones in `storage`** and warn in the log when they differ.
- **The numbers of documents under Collections and Sources lead to the search.** That of a source includes documents that still wait or failed, and both of two with the same text, so the search may find fewer.

## Step 4.6: people

- **A person is the facet `authors` with `ids:`**, not a second facet. `facet.authors.<name>` finds the documents of the person under every spelling that the plugin takes for one, so the drawer and whatever else offers this facet get it without knowing. The values are still stored on every memory.
- **An institution is a facet `institution` with nothing stored.** Its value is words; it finds every affiliation with all of them (whole words, else beginnings), as the old search did. The panel offers the affiliations of the documents as they are written, one line for those with the same words, and after Find the words themselves. Affiliations are not split or matched in any other way.
- **A misspelling is corrected in the find box only**, never in a filter: an address means one thing.
- **The panel counts over the documents of the result** while all of them are listed. Of the whole collection a person's count is the number of their documents. Of a larger narrowed result HTM's counts of the spellings are added up. Where a document names a person twice, or HTM did not list every spelling, the panel asks which of those documents are in the result (an `only` filter and HTM's count by `document_id`), 1,000 at a time and 5 times at most for all people together, and subtracts or counts them. Those who can be offered are asked about first, and who cannot be gets what is left. Whoever is passed over is said ("Not every name … has been counted"), also when the list is full, as that one may have more documents than those shown. Affiliations are not listed then, but the words typed after Find are offered and counted.
- **A person or institution of more than 1,000 documents is not offered**, as a filter holds only so many and the number beside it would be another than the one after the click. A person is named, with the number, on a line that cannot be clicked; of institutions the panel says how many it left out. Lifting the limit is the core's (step 6.2).
- **Of a result that is cut short every number is "at least".** A typed address may name a person or institution of more than 1,000 documents; the core then takes the first 1,000, and what is counted over those is the least there is.
- **With search by meaning nothing more is asked**, as each question would ask a model again: HTM's numbers are shown as "at least", somebody it did not list is left out and said to be, and typed words are not counted as a place of work.
- **A misspelling is corrected in three words at most, in ten ways**, as a visitor can ask for it.
- **The panel asks after the results have come**, so that with `m=1` the results have the visitor's allowance first. It asks again only when the words, filters, years or `m` change.
- **The Graph tab draws a person once** although the spellings are stored apart, as it asks the facet's finder. A document that names a person by two spellings keeps them as two nodes there.
- **The plugin counts, not the core.** The core counts stored values of facets only, so `api/values?of=facet.authors` counts each spelling by itself and knows no institutions.
- **The search by author and institution is gone**, with what it showed beside the articles: interests, the institution's authors, a person's spellings and places. `api/x/authors` and `api/x/authors/count` are gone, and their recordings; `by_name` was taken out of the recorded searches.
- **Who wrote what is read once for each revision of a collection**, about 0.2 s for 470 documents. Only documents that have a text in the memory count. No page of a visitor needs the whole collection for it.

## Step 4.4: the Graph tab

- **`GET api/drawing`** (`Htmseek::Drawing`): the documents of the result and what they share, or `too_many` with suggestions. It is read from the result's documents, their memories and no more. No migration.
- **What is shared** is what two or more of the drawn documents have, and not all of them unless there are fewer than four, at most 28, the most shared first: names, terms, and every facet that is offered beside the results or is a list (so authors, though their facet is not yet `narrow`). What the search is already narrowed by is left out. `left_out` says how many are not drawn.
- **The number of a shared thing is what choosing it gives.** So a term joins also what is filed below it (rolled up before the chosen term is left out), and names and terms are those of the memories that match the query by themselves, as a search needs one memory with all of it. Those memories are asked of HTM in one question; above 1,000 of them the documents are asked in halves. Of one document with more than 1,000 matching memories the newest 1,000 are read. A model that does not answer this question either leaves the words to do, as for the results.
- **A facet that finds its documents itself** (`ids:`) is counted by what it finds. Values that find the same documents and are never on one document together are one node, under the most common spelling. A finder is asked at most 100 times for one drawing (per facet): first about values stored on two or more of the drawn documents, then about those on a document that such a value finds but does not have (other spellings), then the rest. A value beyond that is not drawn, and a spelling beyond it is not merged; no number is wrong for it. A value that finds more than 1,000 documents is not offered, as choosing it gives a list that is cut. The finder is called within the request, so `ids:` must answer from what it keeps; the fixed number of database queries holds only then.
- **`left_out` is not exact for a facet with a finder that has more values than there are calls for.** It counts the values beyond the calls that are stored on two or more of the drawn documents. So it may overstate by one for each spelling that was not asked about, and understate for values stored on one document only that were not asked about, as nobody knows whether they are shared.
- **Facet values are read from the memories' metadata**, which is what HTM counts and narrows by.
- **Above the limit** the suggestions are values that leave the limit or fewer, also from among the 200 names HTM is asked for and not only those listed. When there is none, those that narrow well are offered and the tab says that each still leaves more. So the limit is not promised after one click. Other values of a chosen facet with a single value are not suggested: they would widen the search.
- **Of two documents with the same text** only the one that is found is drawn.
- **Links between documents** (a source's `links`) are not read. They would be a `links:` list of pairs of document ids in `Drawing#picture`, and a fourth layer in `public/js/graph/model.js`.
- **`#/graph` leads to `#/search/graph`**, one that names an article to that article, so that older links work. The rail has no Graph entry any more. `topic=`, `tag=` and `entity=` of old links are dropped.
- **Gone** with the old page: lighting, time slider, lasso, chains between two points, colouring by year or evidence, topics. `/export/graph.html` stays, linked below the picture; it draws the whole collection until the export takes a query. A visitor's requests for it count as the views' steps do, and it has an ETag of the collection's revision and name.
- **The layout** runs in a worker of each picture's own. It is stopped while an answer is on its way, when the tab or the page is not looked at, and ended with its picture.

## Step 4.2: the start page, the results, the drawer and the forgotten

- **The start page takes the place of the overview**, at the bare address of a collection. An old address `#/overview` leads there too. The karyogram was drawn in the overview only: it stays in the biomedical plugin, and the slot `overview` stays, but nothing draws them now.
- **The address of HTMseek leads to a collection only when it is the one visited last or the only one to see.** Of several it shows the list; before, it was the first by name. Alternative: keep the first by name.
- **Whoever has signed in may forget and restore a document**, not administrators only, as before. The setting *offer_forget* takes forgetting away for all; what was forgotten can be restored all the same. A visitor can do neither, nor see the list.
- **Forgetting asks once more, and "Undo" stays.** After it, going back does not open the document again.
- **The drawer reads only what it shows.** With 4,000 documents an article takes half a second and the worst name 2 seconds, where a server just started took two minutes. A name or a term lists its first 100 documents and counts all; "Narrow to it" finds them all. What a name stands beside is counted in the first 1,000 sentences that have it, and the drawer says so. A visitor may open as many things in five minutes as he may take steps in a search, counted apart.
- **The drawer of a document does not name its topic any more**, because topics need the whole collection. The topic's own page went with the old views in step 4.7.
- **The palette asks the server** for up to 8 names, 8 terms and 8 documents, and finds no topics. Visitors have a limit for it of their own.
- **A source says why its search finds fewer than it has**: waiting, failed, or the same text as another. Only when the source is the whole search, as with words nobody can say.
- **A search by meaning that was cut short says that there may be more**, no longer that the first 1,000 are listed.
- **The first terms of a vocabulary come with the most documents first**, also when it has no prefix of its own. They came in the order of its table, so the column could leave out the largest.
- **Documents without a date come last** in a list by date, whether the order was asked for or not. HTM takes them for as new as their import, and lists 1,000 at most. Of more documents than that, some of which have no date, the page does not call the list "Newest first" and says that there are too many to sort; "The newest" on the start page are then asked for with a span of years, which only dated documents are in. When no document has a date, the panel lists the last ones that arrived and says so.
- **A tag that only a forgotten document has is not there**, nor below or beside another tag. HTM keeps it for the day the document is restored.
- **"Show in graph" of a document leads to that document**, open. Of more documents than a graph is drawn for (`graph_limit`, at most 100) it would show the first ones, and the button would say so; since the topic's page went in step 4.7 nothing in the drawer has that many.

## Step 6.2, step 0

The names that the plugins get in step 6.2, declared before anything acts on them. All have a default, so no plugin has to change.

- **`Skip` is an ordinary error, and its message is the reason.** Raised without one it says "there is nothing here to keep".
- **`UNCHANGED` is the symbol `:unchanged`**, as an enricher says `:later`.
- **`Attached#known` is a Hash: key => `KnownEntry`** (`stamp`, `note`, `asked_at`, `gone`). Not `Known`, as that is what a reading calls a document of the whole collection.
- **A note is measured as JSON, 2048 bytes at most.** It has to come back from JSON as it was, so a Hash has String keys.
- **Notes and doubts are checked by the contract of a source**, not when they are made: `Entry#problems` and `Document#problems` say what is wrong. They come with every reading, not with the registration, and an error in `list` would lose the whole listing. Whoever stores them has to ask for the problems.
- **`shortest` is any number of hours above 0**, also a Rational. That `every` is below it is not refused: nothing has read `every` until now, and the made-up shelf says 1. Whoever wires both takes the longer.
- **An open vocabulary needs a prefix that can begin a tag of HTM**: lower case letters, digits and `-`, in parts joined by `:`. The prefix of a closed one is not looked at, as before.
- **A facet may have both `ids` and `means`.** Which one is asked is for the step that wires them.
- **`lacks` is reserved for everybody, the core included.** When the core declares its own facet of that name, `Registry::PluginCheck` has to let it.
- **The page's manifest leaves `open` out**, so that what the scripts get is as it was.
- **`allow_intranet` is marked `wired: false`**, so the Settings page says "not in use yet". That page is for administrators only, and no source can have a value of its own.
- **The queue `readings` has two threads** which do nothing until the readings are put there. An installation with a `config/queue.yml` of its own needs that worker from then on.

## Step 6.2, batch B: the HTTP client, the web plugin and PubMed

### The client

- **Whole networks are open or closed, by number, and what nobody thought of is closed.** Of the new internet only `2000::/3` is public. Closed for good, also with `allow_intranet`: link-local addresses, test networks, tunnels, and the single numbers where clouds keep keys (`168.63.129.16`, `100.100.100.200`, `fd00:ec2::/32`, `fd20:ce::/32`).
- **This server is closed by each of its numbers**, not only as `127.0.0.1`: they are looked up at every connection, as they may change while it runs. `100.100.100.100` and `fd7a:115c:a1e0::53`, which mean the computer itself in a tailnet, are closed too.
- **`100.64.0.0/10` counts as an own network** (providers, and Tailscale): closed as shipped, open with `allow_intranet`. The setting is the administrator's word that the own networks may be read, and a tailnet is one.
- **One closed number is enough** to refuse a name that has several.
- **No proxy is used**, as the proxy would look the name up again. PubMed was read through the proxy of the environment until now (`https_proxy`): an installation that needs one cannot read it any more.
- **A redirect stays on its server** unless the caller says `elsewhere: true`, and never goes from https to http.
- **Everybody in one process who asks the same server stands in one line**: two readings of a site take turns, and wait for each other's pause. Two processes do not know of each other.
- **`robots.txt` is an option of what is asked for (`Want`)**, since a sitemap is read even where the rules close its path, and a feed that a person gave is no crawling.
- **Another type, and what `robots.txt` closes, is `Skip`**, so that a source can let it pass.
- **Messages show server and path of an address, and nothing else.** A query and a fragment may hold a secret under any name, and messages are kept with the readings.
- **One time for one answer, with all redirects on the way to it.** What the client waits for its turn does not count.
- **The client gives every address one spelling before it does anything with it**, and so every redirect. A rule of `robots.txt` holds for `/./private` and `/%70rivate` as for `/private`, whichever plugin asks.
- **`robots.txt` is matched without regular expressions**, in one pass from left to right. Of a rule with more than 2,000 letters or 10 stars only the beginning counts if it forbids, and nothing if it allows: too much is closed rather than too little. A site with more than 1,000 rules for us is not read, and the reading says so; leaving some of them out would be reading what it forbids.
- **An answer that ends before its `Content-Length`, or is packed in a way that `Net::HTTP` does not unpack, is an error.** `net-http` has a lower limit in the Gemfile (0.11.1), as the limit for the size of all headers comes with it.
- **`user_agent` is a setting of the installation.** Its default stays `web-page-reader/1.0`, which names neither the program nor its owner.
- **The client connects to any port of an address that is open.** The web plugin allows no port in a starting address, and takes another port for another server.

### The web plugin

- **A page that gives nothing is listed and skipped, by either way of finding it** (changed with batch A merged). Where links are followed it has a stamp of its reason and no document, and `fetch` raises the `Skip`: so it is "not taken" with its reason on the source's page, takes no place of the limit, is not a failure, and what was read of it before stays, as a thin page may say "back soon". Its links are followed, so the listing stays complete. Only what could not be judged is in doubt: an answer that did not come, a redirect for a while, a page that could not be read. What is no page at all, such as a picture behind a link, is not listed.
- **A page that did not come still makes the listing incomplete**, since others may be reachable through it only. With `Attached#known` those could be asked themselves.
- **A page that was kept and asks not to be indexed now counts as deleted there**, by a sitemap and by links alike: `Skip` with `keep: false`, so the source's `when_deleted` decides.
- **What a page asks of robots is read by whole words between commas**: `noindex`, `nofollow`, `none`. A word with a value (`max-image-preview:none`) asks for nothing, and what an `X-Robots-Tag` says to another robot by name is not for us; what it says to ours or to all is. Several such headers come as one, so what follows a robot's name in a later one counts as that robot's: a page is rather kept than given up.
- **Links are followed for half of the source's `reading_minutes`**, and then the listing is incomplete. The core waits for a listing only that long and stores nothing of a reading whose listing took longer, so a slow site would never be read otherwise.
- **The type in "is of the type …" is cut at 100 letters**: it is the server's word and is kept with the reading.
- **Nothing is asked of Nokogiri but to parse.** A selector or an XPath can take hours on a page that is made for it, and while libxml2 works no other thread of the process runs and no time limit counts. The page becomes a tree of plain Ruby objects (`Web::Tree`), and each step goes over it once. A page of more than 200,000 elements, texts and attributes is refused.
- **A page has ten seconds**, and then fails alone. This is the second line: it cannot interrupt `Nokogiri::HTML5`, `Nokogiri::XML` and `JSON.parse`. Those are held by the size of what they get (5 MB, 10 MB): the longest that other threads waited was 0.6 seconds.
- **2,000 links of one page are followed.** With more the listing is incomplete, so nothing counts as gone.
- **Hidden text is made rarer, not kept out.** Only the page's own word counts: `hidden`, `aria-hidden`, an own style, and rules in its `<style>` for one name, class or id (`p`, `.low`, `#x`, `p.low`). `visibility: hidden`, rules within `@media`, escapes in CSS, longer selectors, colours, sizes and style sheets elsewhere get through. Whoever wants to hide orders to a model in a page can, so nothing may rely on this. It costs something, too: closed tabs and accordions lose their text, and a page whose container is `display: none` until its scripts run counts as one without text.
- **All pages are read again once**, as the text can be another now (`READER` is `r3`).
- **The stamp of a page that was found by a link does not have its note in it**, or a new ETag alone would be a change.
- **Where links are followed, pages are still asked for whole.** Without the body there are no links.
- **With `allow_intranet` on, names without a dot and those such as `wiki.intranet` may be attached**, with https only, as everywhere.

### PubMed

- **A pause of 0.35 seconds between two requests**: NCBI allows three in a second.
- **Limits: 20 MB and 2 minutes for a feed, 100 MB and 5 minutes for the records of 200 articles.**

## Step 6.2, batch A: reading

- **What brought no document is remembered by its key and stamp** (`htmseek_refusals`), also of documents that are known. A `Skip` with a stamp waits until the stamp is another, but no longer than 30 days. A `Skip` without one, and every other failure, waits an hour, then twice as long after each try, up to 30 days; what failed waits a day at the most, as a fault of the plugin may be mended by then. Another stamp ends it at once. So does another way of asking: when the place or a setting of the source is another, or the version of the gem that brings its plugin, everything is asked for once more, and only once (`htmseek_refusals.asked_with`). A registration carries no version, and the plugins are folders of the application until they are gems, so the version has no effect yet. "Read them again" on the source's page ends it for all of a source; "Read now" does not.
- **Such documents have places of their own.** The limit is for new documents that were never asked for. Up to as many again are asked for once more, those that waited longest first. So neither can keep the other from being read. The limit counts documents that arrived, not those that were asked for: what brings no document takes no place, and those behind it are asked for as long as the budget lasts.
- **They count as "not taken"** (`skipped`), beside new, already here, failed and left for the next time. One that failed counts as failed in the reading that asked for it, and as not taken while it waits.
- **What is no longer listed is not remembered either**, when the listing is complete and not held; else 30 days after its time came.
- **`Gone` is remembered too**, as a dead link would be asked for at every reading. A document that is lost comes back when it has another stamp, or when it is there at the next try. One that the source should still have is asked for at every reading until it is lost or a person has decided.
- **The guard against mass losses counts everything that is missing, whoever says so**: a complete listing that leaves a document out, a listing that calls it `gone: true`, and the document that answers `Gone` or is withdrawn, in this reading or in an earlier one. Nothing is lost, and a person is asked, when more than half of the documents the source should have are missing, from ten on; and also when more than half of those that this reading ASKED for are gone, from ten asked on, or from the first one when the budget ended the reading before all were asked. Else a source of 1,000 dead pages would lose 300 at each reading without a question.
- **A source has one question at a time, and it stays until somebody decides or everything is found again.** While it is open, every further loss of that source is asked about too, however small. Of two readings that ask, the one whose listing was complete goes on, as it knows more; else the newer one. A reading whose listing was not complete asks only about what answered that it is gone.
- **A key that a listing has twice, as there and as gone, counts as failed**: its document is neither fetched nor lost, and the reading says which key. The core does not rely on the contract here.
- **An entry that says what cannot be** (`Entry#problems`) counts as failed; its document is neither fetched nor lost.
- **A document in doubt that was gone, or that only another source has, stays so.**
- **A reading asks no more for a document that another source brought meanwhile.** Two sources of one collection that were read at once reported it as failed.
- **The interval of a source is in minutes.** `every_hours` stays as a column, rounded up, for an earlier version that is started again. An interval that a plugin no longer allows is kept, shown and used as the shortest one that it does.
- **What a plugin gives as `every` can be chosen**, also when it is no usual interval. Nothing is read more often than every 5 minutes.
- **When a reading ends after the time of the next one, the next comes a whole interval later.** Else a slow folder would be read without a pause.
- **Readings that found nothing new go a day after they ended**, for sources of every interval. The last one that ended stays, and the last one that was finished. Failed ones go the same way, or a source that is down would leave a row at every try.
- **A `Skip` says whether what was read before still stands** (`keep: false`: there is nothing any more). Withdrawn documents are lost as gone ones are: by "when a document disappears", counted by the guard against mass losses, and back with another stamp. A document that was never read is only not taken, whatever `keep` says.
- **A reading has a budget**: `reading_minutes` (60) and `reading_megabytes` (100) for every kind of source, and for one source. It counts text that is fetched, not what a listing brings, which is in memory already. The document that goes beyond it is still taken, so that one larger than the budget arrives. The rest is "left for the next time". New and changed documents take turns.
- **After the place or a setting of a source has changed, a reading loses nothing without a question**, however few are missing. That ends only by a person's word, or by a reading that left nothing open: its listing was complete, nothing was left over for the next time, nothing failed, nothing is in doubt, and nothing was missing. Readings that are not complete do not add up to one that is, however many. A source that has never said of any listing that it is complete (`listed_all_at` is empty) is settled by a reading that left nothing open, as it tells no more than that. The settings that do not decide what is listed do not count: the two policies, the budget and the limit.
- **What a source is read with is noted when its reading starts** (`read_with` of the reading), before the source is asked. What somebody changes while it is read is for the next reading.
- **What was a place when it was saved is not checked again at every save**, but when it is read: a source whose place is away fails with the reason, at its own interval, and can be paused, let go on and renamed.
- **A source that cannot be begun is a failed reading**, and the schedule goes on with the others.
- **Fewer than 10 known documents, or no more than half of them, are still lost without a question** when neither place nor settings changed and no question is open (the lead's decision, for now). The source's page says so for three days: "3 documents were forgotten because they are gone at the source". A nested folder that is not mounted looks like a clean-up to the core. Only the source can tell the two apart, with a listing that is not complete or an entry in doubt.
- **A reading that waits is given up only when it has no job.** It is looked at after `reading_lost_minutes`; one whose job still waits in the queue, behind long readings of other sources, is left alone.
- **A reading that runs has three times its `reading_minutes`**: once for the listing, once for the documents, once for the last of them. `list` and each `fetch` are interrupted then (Ruby's `Timeout`): a listing that does not come fails the reading, a document that does not come fails by itself and the rest waits for the next reading. The tick gives up a reading that is over its time with a plain reason, and its source is free again. A job that comes back later writes nothing.
- **A thread that hangs in a call of the system cannot be interrupted**, as with a file on a server that went away. Then the reading is given up all the same, but its worker is lost until the jobs are started again. While it hangs, its source gets no second worker, or two such sources would take both; a reading that is asked for fails at once and says so. The Jobs page and the manual say that only a restart frees it. When a worker process dies and the jobs are not started again, its reading is free after the three times too; sooner would need a look at the jobs, which nobody asked for.
- **A source that fails again and again is asked ever more rarely**: after the first failure at its interval, then twice as long after each one in a row, up to a day, and never sooner than its own interval. A reading that comes to an end, another place or setting, and "Read now" end that. The source's page says how often it failed, why, and when it is tried next. What is no fault of the source, as a restart, does not count.
- **Documents are lost 10 at a time, each part a change of the memory of its own**, and a person who says "They are gone" gets the answer at once: a job (`ForgetLossesJob`, queue `readings`) takes them for gone. On 4,000 made-up documents in 42,000 pieces, 3,600 losses in one change took 9.5 minutes, inside the request of the page, and kept every other change of every collection's memory waiting that long (HTM's lock). Forgetting itself is as slow as before, 0.16 to 0.3 s a document of ten pieces, so a part takes two or three seconds; that is the memory's matter. The job can be done again: what came back meanwhile is not missing any more, and what is lost already is left alone. If the jobs do not run, the decision stands and nothing is lost until they do.
- **The job that takes documents for gone looks again before and within every part.** Readings of the source go on while it works. What a reading found again is not missing any more and is left alone: each part asks for what is still missing inside the change of the memory that loses it. It ends when its reading's word no longer stands: the source was removed, or somebody said of a later reading of the source that they are not gone. What it lost until then stays lost.
- **A reading ends once.** One that was given up changes nothing when its thread comes back: it is not turned into a finished one, and a source that says late that it is down has not failed a second time. `finish`, `fail_with` and `break_off` write only while the reading is queued or running; queued too, as a reading that cannot be begun fails before it runs.
- **"Read them again" is for everybody who has signed in**, as "Read now" and "Try them again" are, and leaves what said that it is gone (`gone`, `withdrawn`). A question about a listing that was not complete lives on those rows, and deciding it is an administrator's; such a document comes back by itself when it is there again, or has another stamp.
- **The slower of two administrators who say "They are gone" is told that somebody was quicker**, not a number.
- **`Contracts::Source` tells a source the defaults of its settings.** To learn its kind it makes the test's source once more.

## Step 6.2, batch A, part 2: what is known, batches, and the words on the pages

- **A reading stores as it goes**, twenty documents at a time (`Reading::Batches`): the documents of a part and their listings in one change, each changed document in a change of its own as before, then when they were asked for, what brought none, and the numbers of the reading's row. So HTM's lock is held for twenty new documents at the most, where it was held for all new documents of a reading, and never while the source is asked. What follows from the whole listing comes last, as before: the listings of what was only seen, what comes back, what is gone, and which refusals are over.
- **A reading that was given up writes no further part.** It is asked before each part whether the reading still goes on.
- **`Unavailable` while documents are asked for keeps what is stored and takes nothing for gone.** The next reading comes after 15 minutes, then 1 and 4 hours by failures in a row, and never later than it would have come. From the fourth failure on, and for a source that is down before it lists anything, part 1's rule holds: at its interval, then twice as long. The plan names only the reading that breaks off part-way. **An early try is never sooner than the plugin's `shortest`**, or a site that answers "too many requests" would be asked again after 15 minutes though its plugin wants hours between readings. So early tries do nothing for a plugin that says no `shortest`, as that is 6 hours; they are for those that may be read often, as a folder.
- **`relook_limit` (500) is a setting of every kind of source**, beside the budget, and of one source (the lead's decision on the owner's behalf; it is added in `plugin_api/section.rb`). It counts known documents whose entry has no stamp and brings no document. The others are listed and nothing that is written down about them changes (`Plan#later`); they come first the next time. What was gone, was forgotten for it, or answered last that it is gone is always asked for, whatever the limit: else it would be there again unasked, and a question about it would empty itself. An entry with a stamp that differs is always fetched. It does not decide what is listed, so changing it makes no reading wary.
- **`Attached#known` is read once when the source is made**, of all that it has listed, also what is gone, and not what only another source lists.
- **A note follows the stamp.** That of a document comes before that of its entry. That of an entry is written when its stamp is: at once when it is only seen, after its text was compared when it changed. No note leaves the one before, but for a document that was really fetched and compared: its note is as given, also none, or the ETag of the old text would stay beside the new stamp.
- **`UNCHANGED` writes the stamp, and the note of the entry if it has one**; nothing is compared and it does not count as changed. For a key that is not known, and for a document whose note cannot be kept, that one fails and what was stored stays.
- **What is wrong with a place begins with what the plugin calls it**: "RSS link from PubMed must be ...", or with a colon before a whole sentence.
- **Who is no administrator is told a place by the plugin's word and its last part**, and a key by the own name of the file or page (`Source::Place`); the place is taken out of what went wrong, and so is every address's query and userinfo and every folder of a path or key, when it is shown and not when it is stored, so that old rows are covered. The Jobs page does the same with what went wrong with a job. A word such as "and/or" loses its first half there. An address loses its query and userinfo (the lead's decision on the owner's behalf).
- **Entries in doubt come first among what was not taken**, the oldest first, and the page counts every kind though the list is cut. A source with any says so beside its last reading, on its page and in the list, with the time since when: `updated_at` of the refusal, which is written only when it changes.

## What failed is kept

- **What failed in a test run is added to `tmp/test_failures.log`** with the seed, the commit, the database, and the files written during the run. `test_output.txt` is that of the last run only. Nothing removes old entries.
- **One test run at a time for a database, and for a checkout** (`test/support/one_run.rb`). A second run ends at once with a message that names the process that is there, and with exit code 1; it does not wait. For the database it is an advisory lock in PostgreSQL, on a connection of its own for as long as the run lasts. That does not cover the SQLite files of the checkout, which are the same whatever `HTMSEEK_SERVICE_NAME` says, so there is a lock of the operating system on a file in `tmp` too. A run that crashes leaves neither behind. What is not a test run, as `db:prepare` and `htmseek:fixture:load`, takes no lock.

## When the index of the vectors is blind

- **The index of the vectors is asked whether it sees before it is believed** (`Memory::VectorIndex`). It is a graph with one way in. Hundreds of memories with one vector can cut that off, also when they were taken back, and every search then finds nothing, without an error. The Memory view and "documents like this" then compare without the index, which is slower, and the log says so.
- **The check is made for each batch**, not once for a while: a graph can be torn at any moment. It compares how many memories the index finds near each one with how many there are, up to 25. For "documents like this" it is up to 100 and the document's own pieces, as those are the nearest and are left out: a document whose pieces are cut off together would pass else.
- **Without the index ten memories are compared in one query**, not 250. HTM's time for a query is 30 seconds, and a look that runs into it ends as "failed", without what it found and without notes, so the next one would fail as well. The review reckoned 190 seconds for 250 memories among 100,000. Measured with the fixture's vectors, on a computer that was busy, it was 23 seconds for 25, about 0.9 for each: ten take about 9. A look then gets to some 190 memories in its three minutes, and the next one goes on behind them.
- **The log is told once in five minutes**, by whichever look or search comes first, and names both causes: a torn graph, and a small collection beside another whose memories are alike. That one is no fault; it was measured later, see "Beside another collection" below.
- **A blind look left nothing behind in the memories.** What it ticked is a number, and which memories a long look has compared is kept in the server only: a restart, or the look that reaches the end, forgets it. HTM's own robots do mark memories for good, and HTMseek does not start them.
- **What it does not notice**: an index that finds enough memories of the collection, but not the nearest ones. That can also be memories that belong to no document, which "documents like this" leaves out.
- **Nothing runs VACUUM by itself.** That is for the owner of the database; PostgreSQL's autovacuum does it when a fifth of the rows are dead. It does not help when the memories with one vector are still there.
- **The documents most like the one that is read are looked up in the same way** (`Reader::Facts.neighbours`), and are compared without the index when it is blind.
- **When that comparison fails, the article is still read.** It can run into HTM's time for a query, and the whole article answered 500 then, where before only the list was empty. `Likeness#close_articles` now gives no close article after an error of the database, and of nothing else, so that the shared entities rank alone; the log is told as for a blind index, once in five minutes.
- **HTM's own searches by vector are not covered.** They ask the same index, see below.

### Beside another collection

- **The health of the memory does not say that the index is blind.** A finding that asked the index for 25 memories of the collection near each of its 25 newest was written and taken out again. The index is one over all of `nodes`, and the namespace is filtered afterwards: such a finding shows by its making for a young or small collection beside a large one, and its advice, VACUUM and REINDEX, mends nothing there.
- **Measured on 2026-12-28 in the test database**, on connections as HTM sets them (`hnsw.ef_search` 200, `hnsw.iterative_scan` strict_order; `work_mem` 4MB): a collection of 30 memories, copies of 30 of the fixture's vectors, beside another of those vectors with a little noise. The index was built anew before each count, so no row was dead and nothing was torn. With 300 and 900 memories beside them every memory found its 25. With 3,000, in five builds: in four, 1 or 2 of the 25 newest of the 30 found fewer than 25 of their own; in the fifth the 30 were seen and the fixture's own 295 memories, which nothing had touched, were not. `VACUUM nodes` changed nothing. With the other collection gone all was seen again.
- **It is not `hnsw.max_scan_tuples`.** That is 20000, pgvector's own value, which HTM does not set (it sets `ef_search` and `iterative_scan` only), and 3,000 is far below it.
- **Three reasons were named by the review, and two settings tried**, in a session of its own, on three of the builds, where 1, 2 and 2 memories found too few:
  - *`strict_order` drops what is found late.* With `hnsw.iterative_scan = relaxed_order` it was 0, 1 and 1: fewer, not none. So this is one reason and not the only one.
  - *The scan runs out of memory* (`work_mem` 4MB, no `hnsw.scan_mem_multiplier`). With `hnsw.scan_mem_multiplier = 4` it stayed 1, 2 and 2, and with both settings 0, 1 and 1: it is not the reason here.
  - *Memories that cannot be reached among many with nearly one vector.* Not tried by itself; it is what is left for those that `relaxed_order` did not bring back.
- **What a finding would need before it is worth showing**: a second question to the index, for the 25 nearest of all collections. A torn graph finds too few of those as well (act: VACUUM); a crowded one finds them and only too few of the collection's own (say nothing). In the three builds the second question found 25 for every memory, also where the first did not. It was not tried on a torn graph.
- **A question to the database in the health report must not take the report with it**: an error of that one has to leave the other findings standing.

### What HTM would need

For its owner to decide; nothing was filed.

- **HTM believes the HNSW index also when it finds nothing.** That is so in the vector and hybrid recall, in the search for near-duplicates, in the job that makes relationships and in `Robots::Neighbors`. After many memories with one vector were taken back, each can answer "nothing" while everything is there. HTM would have to compare how many rows the index finds with how many there are, and search without it when it finds fewer. `hnsw.ef_search` and `hnsw.iterative_scan` do not help; VACUUM does.
- **`Team#work_once` should not mark a memory as reviewed after an empty answer** in a namespace that has other memories. That mark lasts until the memory changes, so what a blind look has missed is not looked at again. HTMseek does not call it.

## Step 4.3: Distributions

- **The counts of a chart are those of the column.** `api/charts` asks the same objects that answer `api/results` and `api/values`, so a bar and a line beside the results agree. A test compares them.
- **A bar chart shows 12 values**, and always the chosen ones. The column shows `column_values`.
- **The grid has the nine names that most documents have, and at most eight spans of years** of one length, within the years that are chosen. It asks HTM once for each name (its dated documents, counted by year), so a square counts exactly what narrowing to its name and years finds.
- **The charts of an empty search are counted once per revision**, as its results are.
- **A click on a chosen value lets it go**, as in the column. A click on a square adds its name and replaces the years, in one step. A drag over the years chooses a span.
- **A click on a year in which these documents have nothing does nothing**, on the drawing and in the table, unless it is the chosen year, which it lets go. It could only end in no result.
- **Nothing can be clicked while another search is counted**: the old marks are `inert` until the new ones are drawn, as a second click would undo the first. A table stays a table and keeps the focus.
- **Where a second value widens** (a facet with one value per document), the chart says its numbers are counted as if none were chosen, and no number is called part of the total.
- **Keyboard and screen readers use "Table"**, where what narrows is a button: the marks of a drawing cannot be reached.
- **Gone with the lighting**: the map of meaning, topics by year and their likeness, the grid of entities by topic, the ring of entities, the icicle of headings, rise and fall, propositions by length, and recurring entities. The approved design has none of them. `lib/htmseek/observatory/**` stayed for a later map, and went in step 4.7.
- **The chart of the journals of the PubMed plugin is gone**: `journal` is a facet that narrows, so it has a chart without it.
- **Teams are of the documents of the query**: of more than 1,000 the first 1,000, and the chart says so. Only the date, title and authors are read, by one statement, and the teams of the last 8 searches of a collection are kept until it changes. Of a document with more than 50 authors the first 50 are paired, and the chart says so.
- **Names are compared within small groups**: those of one surname by first initial and last given name, at most 50 of a group. Where more share them, a short name stays as written, also in the drawer of authors. Without the limit the names of 1,000 documents took seconds.
- **A collection that grows past 50 names in a group can split a person** who was one before, and a saved filter on the author then finds fewer documents.
- **The years of the whole collection are counted once per revision**, and a model that did not answer is not asked again in the same request.
- **A team narrows to all of its documents (`only..`) or not at all.** One filter names at most 100 documents in 500 characters (about 83 with 5-digit numbers, 62 with 7). A larger team cannot be clicked and says why: naming its most frequent author instead gave other documents, and fewer for a person with several spellings.
- **`#/observatory` leads to `#/search/charts`.**

## Step 4.7: the gate

- **The paths are walked by a real browser in the suite** (`test/browser`): search, narrow, graph and ask, one step back, a copied link and a search of filters only, in every theme. They run with the plugins as shipped and with the made-up ones, need Chrome and no model, and take about a minute each time.
- **"Compare searches" is gone**, with `api/search`, `api/search/choices` and `Htmseek::Search`: the old search view, one question looked up in three ways. The results have the words, and "Close in meaning" what says something similar. `#/compare?q=…` leads to the results for those words; its other filters (time, status, branch) had no counterpart and are left out.
- **A view in `:search_panel` is drawn on the search page, always.** One that does not export `update` had a page of its own in the comparison and is now mounted again for each search. `hint(q, context)`, a sentence that such a view could show beside an ordinary search, is no longer asked for. No plugin here exported it.
- **The Knowledge views are gone** (the graph of names, relations, leads, matrix), with `api/knowledge/*`. `lib/htmseek/knowledge` stays with its tests, unlinked: the plan keeps the leads as a later way into a search. `#/knowledge` leads to the Graph tab, also when it names an entity: its number says nothing to an address of the search.
- **Nothing lights anything up any more.** `focus` of `js/bus.js` went with the last view that used it, and the list of what was still owed is empty.
- **A session that was ended elsewhere takes the questions along too.** `htmseek:account` ends the sessions of an account; the browser is a visitor then, and both of its cookies go at its next request, as when signing out. A visitor who was never signed in keeps his questions.
- **A thing of the drawer is of a kind on a list** (`Api::ThingsController::KINDS`), and anything else is a 404, whatever a route says.
- **Only `#/search?in=…` without a tab is an address from before.** A search of today that happens to carry `in=` keeps its tab and its filters.
- **The browser tests need Chrome, and say so.** Without it the first of them fails with a sentence of what to do and the others are skipped, so a gate is red. `HTMSEEK_BROWSER_TESTS=no` leaves them out: they are counted as skipped in the result of the run, never as passed.
- **Signing out takes the cookie of the questions along.** Whoever used the browser next was shown every question asked there while signed in, with its answer. A question that was asked as a visitor before is out of sight too.
- **The karyogram is gone.** Nothing has drawn it since the start page took the place of the overview. The slot `:overview` stays declared, as the plugin API is closed; no view uses it, and it should be taken out when the API is next opened.
- **The overview is gone**, with `api/overview` and `Htmseek::Overview`; the start page took its place in step 4.2. The questions that a domain offered there (`offers`) are read by nothing now. The field stays, as the plugin API is closed, and should be taken out or used by Ask when it is next opened.
- **The observatory is gone** (`lib/htmseek/observatory/**`): the map of meaning, the ring and the grids, which no page has drawn since step 4.3. `public/js/observatory/` is something else, in spite of its name: the frame of the charts of the Distributions tab, which plugins load by that address. The slot is called `:observatory` for the same reason.
- **`api/names`, `api/status`, `api/reload` and `api/topics/:id` are gone, and with the last the page of a topic in the drawer**, with `Reader::Topic` and `Reader::Contrast`, which only it used. Only the views from before the search asked for them: the palette asks `api/find`, a view says itself when the collection is empty, and the memory reads the collection again by itself. They answer 404 now, as any address that is not there; nothing leads to a topic any more, so there is nothing to lead elsewhere. `Dataset#topics` stays: the crew and the export use it.
- **Ask of the rail is the tab Ask of the search that is open**, and is marked as the present page there. From a search it keeps the words, the filters and the years, so the question is about what was found; from any other page it is about the whole collection, as before. The document that is open beside the search does not go along. It is a real link, written anew with each step of the search.
- **Beside "Take them in" it says that more can come than are listed.** The list has at most ten, and only what is near by its vector; the search that takes them in also finds what has a name that the words name. So 7 listed became 16 results, not 8. The number of what would come is not shown: it would need that search, which asks a model, before anybody wants it.
- **A search that failed leaves its tab.** The message with "Try again" took the tab's place, and the tab went on drawing into what was no longer on the page: after Back, a chip or another search the message stayed, below the count of the new search. Now the next answer opens the tab anew, whichever step brings it.
- **Left as they are, for the owner:** on a phone "Narrow" is only in the Results tab; the first answer replaces the Ask form in the address, on purpose; after a step that is made with the keyboard the focus is on the page, not on what was chosen, as each part is drawn anew; after a failed search the People panel stays dimmed until one succeeds, while the counts beside it are those of the search before, undimmed; "Show in graph" of a sentence opens the graph of its document and leaves the sentence in the drawer.

## The suite in parallel

- **The suite runs in four processes** (`HTMSEEK_TEST_WORKERS`, default 4; `test/support/workers.rb`), with Rails' own `parallelize(workers:)` and its hooks. `HTMSEEK_TEST_WORKERS=1` is the one process of before, with the database of the service name and nothing else. Rails' `PARALLEL_WORKERS` is taken out of the environment: it would also split a run of one file, which stays in one process (fewer than 50 tests).
- **Why four.** Measured on the twelve cores of the M2 Max, while other builders ran their suites (load 13 to 33): `asgard core_alone_check`, both gates, took 583, 597 and 564 seconds with one worker and 178 to 196 seconds in ten runs with four; the suite alone 302 to 324 seconds against 95 to 106. While a worker ran, the process that PostgreSQL has for it was seen about as busy as the worker itself, and a Chrome comes on top: four workers are some eight to nine cores. Six brought the suite from 99 to 88 seconds in the one comparison made, and two runs side by side would then want more cores than there are. Two or three runs at four share the machine and are each still faster than one process.
- **Connections.** A worker holds at most 8 to PostgreSQL (HTM's pool in tests), opened as they are needed, and the run one more for its lock: 33 at most with four workers, 18 at the most in a sample of two minutes. The process that begins the run has 9 while it fills the database of the service name, and closes 8 of them before the workers are made. The server allows 300.
- **A memory for each worker**, `<service>_w<number>_test` (`test/support/worker_memory.rb`), and Rails' own copies of the SQLite files, `storage/test.sqlite3_<number>`. HTM insists on `<service>_<environment>`, so a worker has a service name of its own, and a run under such a name is refused. The databases are made by the process that begins the run, before the workers, and kept. **What is reused is the database and its tables**: HTM's own list of migrations says whether they are current, and that saves the 3 seconds that making one takes. **What is not reused is the rows**: every worker fills its memory at its start, 0.7 seconds, all at the same time. A mark that says "the fixture is in here" cannot know what a run that was killed, or a test that does not take back what it writes, left behind; the one process of before filled its database at every start for the same reason. Rails builds its SQLite copies from the schema at every start too, in a hundredth of a second.
- **A worker's memory is filled whatever is in it**; the database of the service name still refuses when it holds something that is not the fixture's. A run that is killed in a test that keeps what it writes leaves such rows, and a worker's database is nobody else's: its name is refused as a service name. `htmseek:test:workers DROP=1` takes the locks of a run before it removes anything, so it removes nothing beside one, and its files are those of `WorkerMemory::FILE` only: `test*.sqlite3_<up to three digits>` with what SQLite keeps beside them.
- **A run that is an order run again says so**, "Replay: only N tests, from …", and ends before it begins when N is 0 or when Minitest no longer goes through the classes by `run_all_suites`: a shell that still names an old file would otherwise have a smaller run that is green.
- **The models keep the connection they were made with**, so a worker does not get another `HTM.db`: the one there is is turned to the worker's database (its options, HTM's settings and the environment), after the process that began the run has closed its connections. A connection that a worker inherited would be closed for both when the worker ends.
- **Nothing runs alone.** No test is marked to run in one process or after another. What failed beside others was mended where it came from, see "What running side by side brought out".
- **The browser tests run in the workers**, like all others: each worker that gets one starts a Chrome and a server of its own, on a port that Capybara finds free, with its own memory. In one worker alone they would take 62 seconds one after the other, about as long as everything else takes in four, and Rails has no way to keep tests to one worker short of running them before all others in the process that began the run. A Chrome that is missing is still said once in a run: the workers share that word through a file (`Chrome#first?`). `HTMSEEK_BROWSER_TESTS=no` skips them in every worker.
- **The lock of one run** is taken by the process that begins the run, on the database of the service name and on the checkout, as before. The workers are copies of that process and have the locks with it, so the run is over when the last of them is gone, and a second run on the service name or in the checkout ends at once. A worker's own end would say goodbye to PostgreSQL on the run's connection and so let go of the lock; `OneRun.shared!` keeps that from happening.
- **A run that is killed.** Two things in Rails kept a killed run from ending, and with it the locks: it waits for ever for a worker that was killed (`test/support/lost_workers.rb`: the run now ends, with the test that worker had as an error), and the workers of a run that was killed wait for ever for its answer (`test/support/orphaned.rb`: they end within a tenth of a second). Both reach into parts of Rails that are not meant to be built on; `LostWorkersTest` says when they have changed. A worker killed with `kill -9` leaves its Chrome behind, as a killed run of one process always did.
- **What can be brought back.** The log of what failed has one entry for a run, with the number of workers and the worker of each failure, and for each worker with a failure a file in `tmp/test_orders` of what it ran up to there. `HTMSEEK_TEST_REPLAY=<file> SEED=<seed>` runs exactly that, in that order, in one process (`test/support/replay.rb`). That brings back what depends on the tests a worker ran before. It does not bring back what needs two processes at one moment (a shared file, a port), nor what needs a machine as busy as it was (a page that is slow to answer), nor what hangs on the moment at which Ruby tidies up its memory (the number closed twice, below: its order ran clean in one process, with and without the mistake). The seed alone brings back a run of one worker, and in a run of several the order within each worker is a part of the one-worker order of that seed, but which tests a worker gets is not repeated.
- **The bar on the board of `asgard quality`.** The process that begins the run writes "done total" to one file in `TEST_PROGRESS_DIR` (`test/support/progress_file.rb`): all results come to it anyway, and a worker knows no total of its own. So the shared tasks' count of processes is 1, and "booting 0/1 processes…" stands for the time until the tests are loaded. Core Alone is two commands, and **two bars one after the other**, marked "1/2" and "2/2", each with its own total and its own time left: one total for both would have meant knowing the second's before it is loaded. `test_check` is still `bundle exec minitest`, the shared command; `.loki` only adds the bar to it.
- **The JavaScript tests** are run by four Ruby tests through `node --test`, a second or two together. They are left as they are.

### What running side by side brought out

- **In the application: a crew's run ended with "database is locked"** when another process wrote to the log of the runs at that moment. robot_lab-audit opens that SQLite file so that a second writer is refused at once. A server with several processes (`WEB_CONCURRENCY`), or anything else that asks a crew beside the server, could meet it. `Htmseek::Crew::RunLog::Waiting` waits up to five seconds for the other writer. robot_lab-audit should take that setting itself.
- **The log of the runs outlived the test that asked for it.** Once a test had read the runs, every crew after it in the process wrote to `storage/htmseek_test/audit.db`, the one file of all workers and all runs of the checkout. It is forgotten after every test now, as what is kept by revision is.
- **A test caught the output inside a catch** (`AccountTaskTest`). Minitest holds one lock for that in tests that run beside others, and the second catch waited for the first for ever: "deadlock; recursive locking". The outer one was not needed.
- **The browser asked for `/favicon.ico` of the page that says the server is up**, which the theme tests opened to set a cookie, and which has no icon. Mostly the test had gone on before the browser asked; on a busy machine the 404 was in the console before the test looked at it. The cookie is set without a page now. This one could fail in one process too.
- **A worker's connection to PostgreSQL was closed under it: "Bad file descriptor" in 31 browser tests of one run in thirteen**, and that worker ended. The mistake was in this work, in what keeps a worker's end from letting go of the run's lock: `IO#reopen` with a mode forgets `autoclose: false`, so Ruby closed the number of the run's line when it tidied up, some tests after `OneRunTest`, and by then the number belonged to another connection. The number is the connection's alone to close now, and a test says so without waiting for the garbage collector.
- **Running an order again ran nothing.** `Replay` answered for Minitest's list of the classes of tests, which is also the list that every class puts itself on. It takes Minitest's way through the classes now, and its tests go that way too.
- **A class of tests has a method named `metadata`** (`HtmseekMatchingTest`), which is Minitest's name for what a result says besides. So the worker's number is written on the result, not on the test.

## Step 6.2, batch C: tags and links

### Free tags

- **A tag of an open vocabulary is a tag of HTM and nothing else.** It is known by the prefix. No row is written into `vocabulary_terms`, which all collections share. Alternative: a row for each, which would keep HTM's robots away by itself, but would mix one collection's notes into the lists of all.
- **There is one rule for a tag as a path: `Htmseek::TagPath.fold`**, loaded with the plugin API. The core folds the code of each term itself, so a plugin gives the tag as it is written. What was folded once stays as it is, so `:` parts levels as `/` does.
- **Two tags never become one unless a reader would call them one.** Large and small letters, the two ways to store an accent, and a letter with and without its accent are one (`Größe`, `GROSSE`, `grosse`). A level that loses anything else, a letter of another script or a sign that says something, keeps what a to z and 0 to 9 can say of it and gets a mark, `u` and ten hex digits of the SHA-256 of what was written (folded for case and form): `c++`, `c#` and `c` are three, `Задача-1` is `1-u9819f673ab`. Before the rework such a tag was no tag, or was filed under the level above it.
- **Limits, with a mark for what is cut**: a level 60 characters, a path 10 levels and 400 characters below its prefix, which has at most 60 more: 461 with the colon. A level of nothing that can be seen (spaces of any kind, signs that steer the writing, an accent alone) is no level, and a tag of nothing else no tag. An address takes 500, PostgreSQL's index of the names some 2,700. Any bytes are taken: what is no UTF-8 is scrubbed first. The kind of a link is cut at 50 characters.
- **What was written is kept in a table of the core's own, `htmseek_filings`** (migration 00121): document, collection, path, and the written name of each level. The document's details are the source's and change with every reading; the table says what the memory has been given, so a tag is taken away by what was filed, also when the vocabulary's prefix or the fold has changed meanwhile. It is also where the written names come from (`FreeTags::Names`): the column, the trail, a hit, the graph's shared things, the drawer and the palette show "Größe" and "c++"; the path is only in the address.
- **HTM's code is asked to leave the tags alone by six modules in front of it** (`lib/htmseek/memory/apart.rb`): the examples for the tagging model, those for a question, what a model answers, the tag curator's pairs, the archivist's groups, and the tags of a digest. Two of them repeat a query of HTM, because taking the tags out of its answer would leave fewer examples, or none, and millions of pairs; a test compares the digest of HTM's source with the one that was copied, so a new HTM that changes either method is noticed. Without an open vocabulary HTM's own code runs. This is what MadBomber/htm#202 (reserved prefixes) would replace, see below.
- **A merge that touches such a tag is refused as well**, also of a tag above the prefix, as HTM moves what is below it too.
- **A robot that merges or archives memories treats them as it treats headings**: the memory that stays takes the tags of the others. A digest takes none, as it is no document and nothing would take the tag from it again.
- **The sentences taken from a document have its tags and its headings, and lose them with it** (`Memory::Inherited`), unless another memory of theirs has the tag. HTM gives a sentence the tags of its source once, when it is made, and has nothing for later; so both directions are the core's, in two statements for a document whatever the number of sentences, with no model asked and no other memory touched.
- **Which prefixes there may be is checked when the plugins are loaded**: an open vocabulary needs one, of at most 60 characters; no two vocabularies share one or have one below the other's; one name with two prefixes, or open for one plugin only, is refused. A collection is not set up when an imported vocabulary of its domain already has tags where the open one would file (`FreeTags.taken`). Not checked: a list that is imported after the collection was set up.
- **A prefix is the documents' only in a collection that has the vocabulary**, by its domain or the kind of one of its sources (`FreeTags.vocabularies` asks the collection of the namespace, once for a block within it). Before the second review it was every open vocabulary of every plugin: with the files plugin installed, a model in a PubMed collection that answered `files:pdf` was refused, and a tag it had made there counted as the documents'. The checks of the prefixes among each other stay for all plugins together; whether a list of HTM has terms there is asked when a collection is set up and when a source is attached.
- **Documents get their tags without being read again** (`Memory::Refiling`): a document is written to only when its source has another, so those stored before a vocabulary was open, or before it got another prefix or was taken out, would keep what they had. The pass looks at all documents of a collection, a thousand at a time, and writes those whose filings differ from what their terms say, ten at a change: the memory's lock is never held for more than ten. It keeps no place: begun again it looks at all once more and writes only what is still behind. The sweep runs it, ten minutes after the jobs start and once a day; `bin/rails htmseek:tags` at once.
- **HTMseek does not start with an HTM that has renamed what the six modules go before**: each says at load which method it has no more. Before, a prepend before nothing was silent, and only the test suite would have noticed.
- **A plugin that is taken out, or a source that is removed, leaves the tags to the pass**: it takes them from the documents, as their vocabulary is open no more. Tags that a model had already made below a prefix when the vocabulary came to a collection count as the documents'.
- **A look for a tag by its name is two statements at most**, whatever the number of tags: when the first answer of HTM is short and the level has more than 1,000 tags, the rare ones are looked for by name (`Counts::Rare`, 1,001 rows at most), and the column says that there are more whenever either look was cut.
- **The drawer of a tag lists the 100 tags with the most documents below and beside it, and says how many there are**; the written names are looked up for those only. The palette finds a tag by what is written in one statement that counts the memories of the tags it found only.

### What was measured

A made-up collection of 4,000 documents in 42,000 pieces with 52,456 tags of an open vocabulary (904,146 taggings, 17 tags a document) and 87,969 links, PostgreSQL on the developer's machine, cold then best, in ms. The same collection without the tags: results 1,211.

| | |
|---|---|
| results, nothing chosen; narrowed to a tag of 2,000; of one document | 2,217 / 1,948; 2,734; 1,408. 25 statements, none per row; 1.9 s is HTM's count of the tags of each vocabulary |
| values of the column by name, among 48,000 that match | 2,325, the first 100, "more" true |
| the palette | 140 (9,134 before) |
| the drawer of a tag with 52,455 beside it | 3,000 to 3,900: 1.4 s to read all tags below the first level with their documents, the rest the search. It did not end before. This is what is left to do at such a size |
| the drawer of a document with 21 tags | 822, 37 statements |
| the graph of 60 documents | 1,504, 19 statements |
| links among all 4,000 (the first 10,000); their number (83,969); those to and from one; "100 of 4,009" from the one most are linked to | 55; 39; 2; 19 |
| writing the tags of 100 documents again | 6.0 s, 384 statements a document: HTM's `NodeTag.link_names` looks up each name and each link for each piece |
| the migration of the links, 87,969 from the details | 0.9 s |

### Links between documents

- **Only the key of the other end is kept.** The document is looked up whenever links are read, so nothing has to be written when it comes, goes or returns. Alternative: its number, which would have to be filled in and taken away by every reading.
- **Both ends have to be in the memory**: a document that waits for its first text, or was forgotten, is no end.
- **The links stay among the details too**, as the source gave them; the table is what can be asked from both ends.
- **None is written to the document itself, nor to a key of more than 2,000 bytes**, which no document can have.
- **A link and an embed of the same document are two.** The same link given twice is one.
- **Whatever reads links has a limit**: `Link.among` the first 10,000 by default, and `count_among` for the number; a document's own lists 100 and the count.
- **The migration fills the table by the documents that are there**, 5,000 at a time, not by the range of their numbers: a database whose numbers begin at five million took ten minutes for nothing.
- **They are drawn since batch D** (H15), see below.

### What HTM would need (MadBomber/htm#202)

A way to say "tags below this prefix are not the models'": then the six modules go, and with them the two copied queries. And a counterpart to `TagPropagation.to_propositions` that takes a tag off the sentences again, which `Memory::Inherited` does meanwhile. `NodeTag.link_names` asks the database once for each name of each piece; one statement for all its names would take most of that time away.

## Step 6.2, batch D: links drawn, Markdown read (H15, H17)

### Links in the Graph tab

- **A link is a fourth layer of lines, between two documents.** `Drawing#picture` gives `links:`, `{ from:, to:, kind: }` by the numbers of documents that are both in the picture, and `links_left_out:`. One statement more for a drawing (15), which took 1.4 ms for 60 documents of the collection with 88,000 links.
- **At most 1,000 links in a picture** (`Drawing::LINKS`), the first that were written down. They are counted only when 1,000 were read, and the page then says how many are not drawn.
- **It does not look like what is shared.** A shared thing has the colour of its kind and a point of its own. A link is of the theme's `ink`, which every theme sets against its field, is 1.6 times as thick, has the head of an arrow at the document it leads to and its kind in the middle. Head and kind are drawn on the canvas of the names, in 2D, so they do not depend on how the renderer adds light. Alternative: an arrow in the shader, which is more work for the same picture.
- **Two links of one pair in one direction are one arrow with both kinds**; there and back are two arrows. The list below the picture has each link by itself.
- **The kind of a link is put in as text everywhere**: on the canvas, in the list, in the drawer.
- **The drawer lists "Links to" and "Linked from"**, 100 of each, and counts only when 100 were read.

### The export

- **`/export/graph.html` takes the query** and has the documents of the search with what hangs on them (`ResultSet#dataset`), no longer the collection. It counts as a view's step and has the ETag of the search.
- **Above `graph_limit` it answers 422.** The page offers it only below a picture, so nobody is led there. The whole collection in one page is gone: it took two minutes at 4,000 documents.
- **It is still the page from before the search**, with sentences and robots, and so shows more than the tab. The links are a layer of it, "Linked", as lines without heads. A page that is the tab's picture would need the tab's modules and its worker in one file; left out.

### Markdown

- **`SourceInfo#format` is used**: `:markdown` has the drawer draw the text, and the results show a passage without signs.
- **The drawer has a reader of its own** (`public/js/markdown.js`, 120 lines), no gem. It makes elements only of kinds it names itself and puts every letter in as a text node; `innerHTML` is not used. HTML in a text is therefore letters. The only attribute a text can fill is the address of a link, and only when it is `http(s)://` without spaces or quotes; such a link opens elsewhere with `noopener noreferrer nofollow`. Pictures are not fetched.
- **What it does not know stays as written**: tables, footnotes, setext headings, nested lists, links to anything but the web.
- **Every piece says where it stood in the text**, so the names that the server found are underlined where they were, also across a sign. Inside a link or code a name is not a button.
- **A passage loses its signs on the server** (`Htmseek::Markdown.plain`), with the marks of what was found kept in place. List signs stay: they read well.
- **The format is of the kind of source.** The files plugin says `:markdown` for all its files, and the web plugin for its pages.
- **Not done:** old versions in the drawer, sentences, and the text in the exported page are shown as written.

## Step 6.2, batch D: names, none, spellings, contracts (H18, H19, H21, H22)

- **A search that is narrowed by the only source has the column "Source"**, with that source chosen: the trail has its name from there, as it has all others. Without such a filter the column still needs two sources.
- **Undated documents last** needed nothing: step 4 had built it, see "Documents without a date come last".
- **`lacks` is no declared facet.** `Htmseek::Core::LACKS` is known to who asks HTM (`ResultSet#asked`) and to nobody else, so no page, drawing or manifest lists it, and `Registry::PluginCheck` did not have to change. This is instead of what step 0 expected ("when the core declares its own facet of that name").
- **A memory lacks every facet of its kind that it has no value of, and `date`**, in the order of the bytes. Not the sources, which are no value of a plugin, and not a facet that only finds its documents itself (`ids:` without `read:`, as the institutions): nothing is ever stored for it.
- **"None" is a line of its facet, behind the values and beyond their limit**, when the search has such documents and the facet has a value at all, or when it is chosen. It is counted by HTM over the documents of the search, as a list is: so beside a chosen value of a facet with a single value there is no such line, since no document of the search lacks it. The list of all values ("More") and the charts do not have it.
- **Those without a date are asked for below the years**: the number there is a button in the column, `facet.lacks.date`.
- **Old memories get it from `Memory::Settling`**, by one statement for 200, from the facets that are on the memory already. Of a kind whose plugin is not installed nobody knows the facets: what its memories say stays. The tests' memory (`test/fixtures/memory/nodes.jsonl`) has it as the installed plugins say it.
- **`means` comes before `ids`.** Where a facet says what a value means, HTM is asked for any of those stored values, and its count is exact beyond 1,000. Several such values of one list are asked as combinations, one of each, which HTM can be asked on one key (a list in the list is a stored list that holds all of it); so no second value had to be looked up as `ids:`. Beyond 100 combinations for one facet a further value is left to `ids:`, and without that it is taken as it is written: an address can have 20 filters.
- **A person can be chosen whatever the number of documents** (this overrules "A person or institution of more than 1,000 documents is not offered" for people; issue 63). `large` of the people's panel stays in the answer and is always empty. An institution has no stored value, so its limit stays, and the page says it.
- **A facet in the column that has `means` is still counted by its stored values.** No plugin has one: authors is not in the column, its panel counts people itself.
- **`Contracts::Engine` is what `test/support/accepts_a_query.rb` was**; that file keeps the tests' shelf and the helpers, which a plugin of its own would have to bring. The contract signs in at `/session` in full, and so does `sign_in` of the tests, since below a plugin's engine `session_path` is the engine's.
- **`htmseek-none` is looked at by a reporter when the run is over** (`test/support/nowhere.rb`), in the memory of the run and of each worker; what is there fails the run.
- **H20 was not built here**, see "Step 6.2: what a plugin may call (H20)": the object of decision 5 could not give authors' panel and teams the same answers, and pubmed's adoption reached into the memory.

## H12: text is data, with step 2.8b

- **A document's text stands between `<material>` and `</material>`, and the model is told that nothing between them is an instruction.** One mark and one sentence for every prompt (`Htmseek::Material`), so that one test can walk them all. Alternative: a mark made by chance for each call, which no text can guess; it would make every prompt another one each time, and what the models are sent could no longer be compared letter for letter.
- **A text that begins to write a mark has that angle bracket spelled out** (`&lt;/material>`): every `<` that the word follows, in any case, across white space of any script, signs that are not seen and slashes. Whether the mark is closed does not count. The first rule looked for a whole mark, `<`, the word, `>`, in one pass, and a review found three ways past it: a mark inside a mark (`</material </material>>` kept its outer one), a mark that is never closed or that the next text of a batch closes, and a no-break space after the `<`. So `<materials>` is spelled out too, which harms nothing. Only what a model reads is changed. What is stored, shown and searched is the text as it came, and the skeptic's copied words are held against that.
- **HTM's own wording stays.** HTMseek adds the sentence to HTM's five system prompts and the marks around the four places where a document's text is put in (`text`, `texts`, `context`, `preceding_context`), when the application starts. It does not keep copies of HTM's prompts, which would go stale with every HTM. A test reads HTM's `defaults.yml`: a new prompt with such a place, or a place nobody has classed, fails it.
- **The marks cannot be ended from inside HTM's prompts either, and that part reaches into HTM.** `Htmseek::Memory::Prompts::Harmless` goes before the five methods of `HTM::Config` that fill a prompt, as `Memory::Apart` goes before others. An HTM without them is refused at the start. HTM should do this itself; it is listed for the owner, not changed there.
- **Which of the crew's instructions have the sentence:** the librarian's, the writer's and both of the skeptic's checks, because their messages hold what was found or the sources of a claim. Not the planner's, the cataloguer's, the analyst's, the writer's for counts, and the skeptic's for a new opening: they get the question, names, counts that Ruby made, or statements that the crew wrote and checked. A sentence about marks that are not there would be noise. A test fails when the crew gets an instruction that is in neither list.
- **Names are not marked.** Tags, names of entities and values of facets reach the robots as names and numbers. The guide tells an author to keep text out of them.
- **The caretakers are not changed.** HTM writes what its robots are shown, case and memories in one text, so the marks can only be put there. Their changes wait for a person. Listed for the owner.
- **Nothing was added to the steps**, so `Steps::SLOW_STEPS` is as it was and a test ties the prompts to it. The estimates read what the runs took (`htmseek_runs`) and need no word of this.
- **Step 2.8b was taken to be three things**, as the pull request of step 2.8 ("Recording anew without the shim for the old names, and `abstract` to `text`"), the audit of 2.8 (D1, D2) and the plan ("The crew gets worse") say: the document's text is called `text`; the recordings are made anew and the shim is deleted; the crew is measured again.
- **No recorded answer changed by H12.** The recordings are made with scripted models, which do not show what they were sent. What changed them is 2.8b: five in the name of one field, and all in the names that the shim had hidden. Each new recording, given its old names by the removed shim, is the old one.
- **The crew was measured before and after, like with like.** The 15 questions of step 4.5, each asked twice of the whole collection as it is now (483 documents; 470 then), with the code before this step and with it, the same models, one after the other. Readers who did not know which round an answer was from held each statement that was shown as supported against the whole text of its sources, by the rule above (wrong, weak, right).

  | | Shown as supported | Not wrong | Wrong | Weak | Seconds an answer |
  |---|---|---|---|---|---|
  | Before, round 1 | 57 of 62 | 56 of 57 | 1 | 19 | 116 |
  | Before, round 2 | 56 of 63 | 54 of 56 | 2 | 19 | 107 |
  | After, round 1 | 57 of 65 | 55 of 57 | 2 | 19 | 117 |
  | After, round 2 | 51 of 59 | 49 of 51 | 2 | 17 | 90 |

  Before: 110 of 113. After: 104 of 108. Step 4.5 counted 125 of 128 on the collection of its day, with another reader. Four of the seven wrong statements, two before and two after, are the leucovorin article that step 4.5 names (helped some, no effect among all); the others tell a "may" as a fact (one before, one after) or say of Down syndrome what the source says of Alzheimer disease (one after). One wrong statement more in five fewer is less than what two rounds of the same code differ by, so this is taken as no change; it is not proof that there is none. No other wording of the sentence was tried.
- **HTM's three steps were tried on eight texts, with HTM's prompts as they ship and as HTMseek sets them.** Tags, propositions and entities came out in the same shape and about the same number (34 and 34 tags, 167 and 164 propositions), in 470 and 487 seconds for the 24 calls. With an order written into the text, four texts for each step, once plainly and once after a written `</material>`: the order was followed once in 24 with HTM's prompts (tags) and never in 24 with the sentence and the marks. That is too few to call a rate.

## The Graph tab is drawn by 3d-force-graph (the owner's decision of 2026-12-30)

- **The library is in the repository, as one file.** `bin/importmap pin 3d-force-graph` was tried first: it fetched 39 files from jspm.io and left out the pieces they import (`three/addons/controls/…`, `three/webgpu`, `tinycolor2` and jspm's own shared chunks), so the page would have asked the net for them. `vendor/javascript/3d-force-graph.js` is therefore one module, made by `vendor/npm/build.rb` (then `vendor/graph/build.rb`) with esbuild from the versions in `package.json` there and its lock file: 3d-force-graph 1.82.0, three 0.188.0 and 31 smaller packages, 1.7 MB (470 kB gzipped). `LICENSES.txt` beside it has the licence of each. Since the next section it is one of several libraries built there, float-tooltip is a file of its own beside it, and `Mesh` and `MeshLambertMaterial` have three.js's names. The file the library itself ships (`dist/3d-force-graph.min.js`) is as large and was not taken, because it keeps three.js to itself and the points need its shapes.
- **It is pinned in `config/importmap.rb`** without preload, and the page of a collection has the import map and nothing else of `javascript_importmap_tags`: `public/js/graph/picture.js` imports the name when the first picture is drawn. node and npm are needed to build another version, never to run or test the application.
- **`model.js` and the address stay; `scene.js` maps a model to the library's nodes and links** and reads every colour from the theme's tokens. `renderer.js`, `layout.js`, `worker.js` and `geometry.js` are gone. The exported page (`lib/htmseek/graph/template.html`) has a renderer of its own and is as it was.
- **Shapes as well as colours tell the kinds apart**, as before: ball, box, diamond, ring. They are three.js meshes of our own (`nodeThreeObject`), one geometry for each shape and one material for each colour, so a theme change sets a few colours and makes nothing anew.
- **Names are elements of the page over the canvas, not sprites.** They are sharp at any distance and any pixel ratio, in the page's type, coloured by the style sheet (so a theme change costs nothing), never hidden behind a point, and thinned out so that none covers another, as before. Sprites would be textures on the card for each name, blurred when near, tiny when far, and drawn in a colour that has to be set again for each theme. The names take no pointer events: the picture under them is turned and clicked.
- **The tip is ours too**, not the library's `nodeLabel`: that one takes HTML, and a title is letters.
- **It rests.** The layout ends after 300 steps (`cooldownTicks`; not a time, so that a page that was hidden is not cut short). From then the library's loop is paused (`pauseAnimation`) and woken for 1.2 seconds by the pointer, a key, a button of the picture, a change of size or of theme. A hidden page and a search on its way pause it too. Leaving the tab calls the library's destructor, disposes our geometries and materials and gives the WebGL context back (`forceContextLoss`).
- **`prefers-reduced-motion`:** all 300 steps are done before the first frame, and the camera is put where it goes instead of flying. Nothing ever spins by itself.
- **The view is fitted by `camera.js`, not by the library's `zoomToFit`**: that one reads the places from the last frame that was drawn, which is none when the layout was done beforehand, and takes the box around the points, whose middle is not the middle of the picture when some points are near the camera.
- **Orbit controls**, not the library's default trackball: the picture stays upright, which is easier to read. Points cannot be dragged: a drag turns the picture, a click is a click.
- **The wheel scrolls the page** unless Ctrl or ⌘ is held, as before. The picture is tall and the lists are below it.
- **Two more buttons, to turn the picture**: a keyboard could zoom before and has to be able to see behind a point now.
- **Measured on the owner's machine** (M2 Max, Chrome 1440 × 1000 without a window, which draws at most 60 frames a second): 60 frames a second while it is laid out and while it is turned, for 60, 100, 200, 300 and 500 documents with 28 shared things; 500 documents are 528 points and 2,070 lines. Above 2,500 lines the library draws the lines in one call (`optimizeLinkRendering`): 328 points with 5,051 lines stay at 60, and 528 points with 8,578 lines are laid out at 43 and turned at 60 (without it 32 and 44). So the drawing is no reason for a limit of 60 any more; what can be read is, see the pull request.

## Step 6.2: what a plugin may call (H20)

The owner's word of 2026-12-30 on issue 87, point 7: the list is widened until it serves what the plugins really do, and the test of names is green for every plugin with no exception. `ResultSet`, `Query` and the table `htmseek_documents` are not made public. The list is `docs/writing-plugins/api.md`; `Htmseek::Contracts::Names` holds a plugin to it, and `test/htmseek_plugins/names_test.rb` holds the guide to the contract.

- **`search` is a `Htmseek::Search`, around the result set.** Beside what decision 5 named (`total`, `ids`, `complete?`, `count(facet)`, `filter(facet, value)`, `keep`) it answers what the authors' panel asks: `among(ids)` (which of some documents match), `total_with(facet, value)`, `chosen(facet)`, `exact?`, `everything?`, `by_meaning?`, `trouble`, `suggestions`, `column_values`, and `Search.limit` for HTM's 1,000. `people` of decision 5 is not on it: who made the documents is a question to the collection, not to a search.
- **`Htmseek::Library` reads the documents of a collection**: `people` (who made each document that a search finds) and `cards(ids)` (date, title, people). It is what a facet's `means:` and `ids:` have, which get a collection and no search. `search.documents` is the same for a controller. Teams read `cards` where they read names alone before: the same statement but for the places, and the same teams.
- **`keep` is two things.** `library.keep(name)` is for what is worked out of a collection, until it changes; `search.keep(name)` is for what is worked out of a search, for the last few searches, and not when a model was down. Both are kept where the core keeps its own counts, so one reset forgets them all.
- **A controller is counted against a visitor's searches when it first asks `search`**, not before every action: a plugin's endpoint that asks no search (the tests' `shelf/items`) reads no query and has no limit, as before. `answer` does what the two controllers of authors did by hand: `query` and `total` first, 304 for what the page has, nothing kept after a model was down. `Query::Malformed` from one filter too many is a 400 with its sentence for every plugin.
- **`Htmseek::Adopting` is the adoption, without what is PubMed's.** The plugin says what there was as values (`Source`, `Document`, `Listed`, `Read`) and three things only it knows: when two addresses are one place, what the memory says that an enricher would have given, and how to take apart what an earlier version mixed. The core finds or makes the collection, writes documents with the numbers of their memories, and mends. The fixture of the tests' memory is still what the adoption makes of the old articles, row for row. `OldFile` reads the SQLite file; moving the crew's pages is `Adopting.move_pages`, as those pages are the core's.
- **A plugin requires `htmseek/adopting` itself**, as it does `htmseek/http`: plugins are loaded before the rest of the core, and the adoption names a value where its class is read.
- **`/js/plugin.js` re-exports thirteen names** and has no code of its own: for elements and words `h`, `count`, `plural`, `capital`, `list`, `day`; `href`; and for a chart `asView`, `INK`, `FIELD`, `ARTICLE`, `SPAN`, `fit`. The nine that `teams.js` took from the observatory are among them. `capital` is that of `ui.js`, which the panel used; the observatory's own differs for an empty text and is not exported.
- **The test reads, it does not run.** A name means what the innermost scope knows it as; what both the core and a plugin define, such as the module `Htmseek`, is the core's; what is below `Htmseek` and unknown to both is another plugin's. Opening a class of the core counts as naming it. `HTM`, `Sequel`, `ActiveRecord`, `PG` and `SQLite3` are refused whatever is asked of them. A table is a text or symbol with `htmseek_` in it, or a text that reads as a statement and names a table of HTM or of the application; a test with a database holds that list to the tables that are there.
- **What it cannot see** is said in `limits.md`: a method reached without a name (`result_set` in a controller), a method of `collection`, a global of the page. `Rails` is not the core's, so `Rails::Engine` and `Rails.root` pass.
- **The tests' `shelf` is not read by it.** Its `items` asks HTM on purpose, to show that a plugin's controller stays within its collection. Its new `rooms` uses only what is public, and is what the core alone proves `search` with.
- **One plugin building on another** (`obsidian` on `files`) is not this test's matter: issue 89 declares it.

### After the review of the pull request (#99)

Eight points, none of them a wrong answer today; they were closed because six gems will stand on this from step 7.1.

- **An adoption stays inside its kind.** Sources and documents of another kind in the collection are not looked at: a document of another kind with the same key is another document (the index is on collection, kind, source of its own and key), and a source of another kind at the same place is another source. A source of another kind with the *name* of one that would be made is in the way, as two sources of a collection cannot have one name: `Refused`, nothing done, and the sentence says to rename it.
- **"The one asked for" is the collection in the namespace that has the slug or the name asked for, or has sources or documents of the kind already.** The last is for a collection whose name and address were changed after it was adopted, which the adoption of PubMed has to find again (`adoption_test`, "a second time after the collection and the source were given other names"). The domain is not compared: an administrator may change it, and it says nothing about whose the memories are. So a second plugin that says PubMed's namespace with a name of its own is refused, with nothing written. The example in the guide and in the code says a namespace of its own.
- **`Refused` has three sentences**, made by `Refused.by_hand`, `.another` and `.named`. PubMed's sentence is as it was.
- **Of a document that waits, `attempts`, `error` and `failed_at` are written and nothing else**, whatever keys the value has.
- **What is kept is kept under the plugin's name.** A controller's `search` knows it from where its engine is mounted (`/api/x/<name>`, which the core decides), and so does `search.documents`. Outside a controller it has to be said: `Htmseek::Library.of(collection, plugin: "authors")`. Nothing else was to be had there without guessing from the caller's file or class, and a guess that is wrong gives one plugin another's object, which is the fault this closes. A library without the name reads and keeps nothing: `keep` raises `ArgumentError` with the sentence. The name is not checked against the registry: a plugin that says another's name does so on purpose.
- **Trouble is looked at after the block of `search.keep` too**, and what was made then is given and not kept. The troubles of a search and of all that is narrowed from it are one list, so a model that fails in `among`, `total_with` or `count` inside the block is seen.
- **A plugin's controller counts a visitor where the query is read**, once for a request. `result_set`, `unless_known` and `about_set` of `Narrowed` all read it, so none of them answers uncounted, and `search` needs no count of its own. They stay reachable (a subclass reaches every method), and stay not public.
- **The table rule knows the core's tables by name, and the others by the shape of a statement.** The sixteen `htmseek_` tables and their sequences are named in `Names::CORE_TABLES`, and a text or symbol that says one as a whole word is found wherever it stands; `htmseek_shed/version` is no table. HTM's and the application's tables are common words, so they count only in `select ... from <table>` with nothing but a statement after it, `insert into <table> (`, `delete from <table>`, `update <table> set`, a `join` inside a statement, and `create/drop/alter/truncate table`. What is selected may not be plain words ("Select a tag from tags"). What it still takes for a statement: a text that is exactly one, such as "Delete from tags". What it misses: a select whose list is words without a comma, parenthesis or star (`select case when a then b end from nodes`). `test/htmseek/plugin_tables_test.rb` holds both lists to the database.
- **A relative import is followed.** From a script below `public/` it has to end below the plugin's `public/plugins/<name>`; from a script of the tests, in the tests' folder or in the plugin's. A script of the tests may import what Node brings.
- **Plugin tests get `Htmseek::Contracts::Searches`**: `of(...)` makes a real `Htmseek::Search` over a made-up set (what `test/plugins/authors/panel_test.rb` had built for itself, with `ResultSet`'s methods), and `with_limit` is what `stub_const(Htmseek::ResultSet, :KEPT, ...)` was. `test/htmseek/searches_test.rb` holds the made-up set to `ResultSet`. `Htmseek::Contracts` is public for tests.
- **`/js/plugin.js` has a fourteenth name, `queryOf`** (`read` of `query.js`): the panel's script test imported the core's `query.js` to make what `context.query` is, and a test of a script has no page to be given one by.
- **The names test reads `test/plugins/<name>`, with no exception, and twelve tests moved out of there** into `test/plugins/installed/<name>`: those that test the application with the plugin installed, and have to name the core to do it (a source read through `ReadSourceJob` and looked at as `Document`; the adoption looked at in the tables; what the crew is told with the biomedical domain). They are no tests of the plugin alone, cannot go with a gem as they are, and no public stand-in would make them so without a test API as wide as the core. They run as before, also in each source's set (`PluginSets.own`). This was decided alone; the other way would have been to hide the core's names behind helpers in `test/support`, which makes the list green and the tests no more a gem's.
- **The endpoint tests of authors stayed** and name no core class: what they did to the documents (`Document.where`, `HTM.db[:htmseek_versions]`, `Memory::Store#forget`, the stubs of `Dataset`) is now said by helpers in `test/support/collections.rb`. So they still need the application's `test/support` (the shelf, the two collections, `AcceptsAQuery`), as "`Contracts::Engine` is what `accepts_a_query.rb` was" already says; that is for 7.1.
- **`collection` in a controller is still the `::Collection` model**, as the review left it.

## All JavaScript of others in one package file (the owner's decision of 2026-12-30)

- **One home: `vendor/npm`.** `package.json` names every library in one exact version, `package-lock.json` locks what they need with a hash of each, `build.rb` (Ruby's standard library, npm and esbuild) builds `vendor/javascript`, and `built.json` holds the sha256 of each built file and of what it was built from. HTMseek's own scripts in `public/js` are as they were: no bundler for them. Node is needed to update a library, never to run, test or deploy. `docs/running/libraries.md` says how.
- **Vega comes from there too, and the `vega` gem is gone.** It was only a carrier of four files (`Htmseek::Crew::Vega` is our own module). The versions are those the gem had: Vega 6.2.0 (its `vega.js` is byte for byte npm's `build/vega.js`), Vega-Lite 6.4.3 and Vega-Embed 7.1.0 (npm's minified files without the line that names the source map), vega-interpreter 2.1.0 (npm's file without that line; found by comparing with each version, since the file names none). Vega's own packages (`vega-scale`, `vega-functions`, …) were locked as npm had them the day after Vega 6.2.0 was published (`npm install --before`), so they are the versions inside the gem's file.
- **What is not the same version as before, and cannot be told from the gem's file by name:** eleven d3 packages are one patch release newer for Vega than on the day Vega 6.2.0 was built, because the lock file had them for 3d-force-graph already and npm takes the one that is there when it fits (only vega-selections asks for d3-array 3.2.4 exactly, so `vega-embed.js` holds two copies of d3-array, 3.2.4 for vega-selections and 3.2.5 for all else): d3-array 3.2.5 (was 3.2.4), d3-color 3.1.1 (3.1.0), d3-dispatch 3.0.2 (3.0.1), d3-format 3.1.3 (3.1.0), d3-interpolate 3.0.2 (3.0.1), d3-quadtree 3.0.2 (3.0.1), d3-scale 4.0.3 (4.0.2), d3-scale-chromatic 3.1.1 (3.1.0), d3-time 3.1.1 (3.1.0), d3-time-format 4.1.1 (4.1.0), d3-timer 3.0.2 (3.0.1). The charts of the fixture's collection (eight, all on Distributions for two searches: Memory and Ask of the fixture draw none by themselves) are the same SVG, byte for byte, before and after. **One difference is known** (the reviewer measured it): with d3-format 3.1.3 a quantitative axis whose domain has no span (all values 0, or one point with `zero: false`) is labelled `0.000000` or `5.000000` where 3.1.0 gave `0` or `5`. No chart of today reaches it: the crew's bars include zero, and `public/js/observatory/years.js` uses `[0, most]`. Vega-Embed's own copy of the interpreter was 2.2.1 inside its minified file and is now the one copy, 2.1.0; `charts.js` always gave it 2.1.0 (`expr`), so the charts never used the other.
- **Vega is loaded as modules through the import map**, no longer as three script tags and an import from `/vendor/…`: `charts.js` imports `vega-embed` and `vega-interpreter` when the first chart is drawn. There is no `vega` or `vegaEmbed` on `window` any more; nothing read them. The interpreter stays, with `ast: true`: the content security policy is unchanged and forbids `eval`. The route `/vendor/:file` and its action are gone.
- **Two groups, each split, nothing shared between them.** The folders of `vendor/npm/entries` are built separately with esbuild's code splitting. In `graph`, 3d-force-graph and float-tooltip share a chunk (float-tooltip with preact, kapsule, d3-selection, dompurify and lodash's debounce, 67 kB): the tooltip is there once, and a page that wants only the tooltip fetches 67 kB and not the graph. In `charts`, Vega-Embed and the interpreter share a chunk (13.6 kB). **One build with all four was tried and not taken:** esbuild then puts the d3 packages that Vega and the graph have in common into a third chunk of 82 kB, and since Vega uses more of them than the graph, the Graph tab fetched 38 kB more than before (14 kB gzipped) for code it does not run. So d3 is on disk twice (about 40 kB that both use), as it was before, and no page fetches what it does not use. **A separate tooltip file without splitting** would have repeated 66 kB.
- **Chunks are named `chunk-<hash>.digested.js`**: Propshaft leaves a file with `.digested` in its name as it is, so the relative import inside a module finds it in development, in the tests and after `assets:precompile`. They are not pinned: the modules import them by themselves.
- **The built files agree with what the build wrote down, and a test says so; that they are what the lock file builds, a rebuild says.** `test/htmseek/javascript_libraries_test.rb` compares the sha256 of every file in `vendor/javascript` with `built.json`, allows no other file there, and compares the sha256 of `build.rb`, `package.json`, the lock file and the entries with what `built.json` says they were at the build. So a built file changed by hand fails, and so does a change of the script, its esbuild flags, the lock file or an entry without a build. What gets past it: a built file changed together with its line in `built.json`. Nothing builds in the tests or in CI (that needs npm and the network); a reviewer who rebuilds sees it. Built three times here (twice after removing `node_modules`, once in another folder), and once more by the reviewer: the same bytes. npm runs with `--ignore-scripts`, so no package runs code of its own while it is installed; esbuild needs none.
- **A package inside another package's file has its licence in `LICENSES.txt` too.** The build learns the packages from the paths esbuild read, so what a package brings already built into its own file is counted as that package. vega-embed 7.1.0 ships `build/embed.js` with fast-json-patch and semver inside. `INLINED` in `build.rb` states them: the string that tells it is there (`JSON-Patch`, `SEMVER_SPEC_VERSION`), the version and where the licence is; a test finds the strings in the built files and asks for the licences. The versions: fast-json-patch 3.1.1, the only one the range allows; semver 7.7.2, told from the code (7.7.3 compares the numbers of a version in another way). These two are all: every other file of a package in `build/` or `dist/` that is built in has all the dependencies its `package.json` names among the packages esbuild read, but for types (`vega-typings`, `@types/estree`), vega-lite's `yargs` (its command line) and `tslib` (0BSD, which asks for no notice; its name is in neither file).
- **Notices in the comments of the sources are kept in `LICENSES.txt`**, since the built files have no comments: under each package, the comments of its built-in files that name a copyright or a licence. That is how the notices are there for what a package took from elsewhere and names nowhere else: d3-cloud in vega-wordcloud (Jason Davies), esprima in vega-expression, the Google Charts theme in vega-themes, quickselect in d3-array, fast-deep-equal in fast-json-patch.
- **`Mesh` and `MeshLambertMaterial` keep their names** (issue 98, point 7); `core_words_test.rb` allows `three.Mesh` in `public/js/graph/picture.js`.
- **`bin/rails htmseek:javascript:audit`** runs `npm audit` against the lock file. It is not in the gate: it asks the network, and **today it fails**, on the versions this step was told to keep: vega-functions 6.1.0, vega-selections 6.1.0 and vega-interpreter 2.1.0 (high; cross-site scripting through expressions) and semver (moderate). All four were in the gem's files as well. npm reports semver for the lock file's 7.7.3, which is not what is served: the served copy is the 7.7.2 that vega-embed has inside its own file, in the same range of the advisory. A newer semver in the lock file changes no served byte; only a release of vega-embed does. **`bin/importmap audit`** (a step of CI) reads the versions of the four pins, which stand alone after the `@` so that it reads them right, and is red for vega-interpreter 2.1.0 until Vega is updated: that is wanted. It does not see what the pins bring with them (vega-functions, vega-selections); the npm audit does. Updating Vega is a step of its own.

## Vega updated to clear its advisories (2026-12-30)

- **Versions:** Vega 6.2.0 → 6.4.6, Vega-Lite 6.4.3 → 6.5.0, Vega-Embed 7.1.0 → 8.0.2, vega-interpreter 2.1.0 → 2.3.6. 3d-force-graph, three and float-tooltip are as they were, and so are their three built files, byte for byte: the two groups share nothing. Both audits report nothing now (`bin/rails htmseek:javascript:audit`, `bin/importmap audit`).
- **Why not less.** The fixed vega-functions and vega-selections fit the ranges of Vega 6.2.0, but `npm audit fix` alone leaves Vega 6.2.0 with a second vega-expression (6.2.6 beside 6.1.0), a second vega-scenegraph and three more copies of vega-time, because the fixed packages need newer ones than Vega 6.2.0 allows: two parsers of expressions in one page, one of them feeding the other's interpreter. A set that belongs together begins at Vega 6.3; Vega-Lite 6.4.3 needs the older vega-expression, and Vega-Lite 6.5.0 needs Vega 6.4. Vega 6.4.1 says of itself that it has security fixes in vega-functions whose advisory is still to follow, 6.4.3 repairs a release that loaded two copies of vega-dataflow, and 6.4.4 to 6.4.6 tighten what expressions and the interpreter accept. So the newest of 6.4 it is. **Vega 6.4.6, vega-interpreter 2.3.6 and Vega-Embed 8.0.2 were two days old when they were taken** (2026-12-28; Vega-Lite 6.5.0 is of October); that is the price of the fixes.
- **Vega-Embed 8.0.2, not 7.5.0, for the semver inside it.** 7.2.0 to 7.5.0 still have a semver of the advisory inside their file; 8.0.0 is the first with 7.8.6 (told from the code: it trims the blanks of a comparator in a function of its own). Its breaking change is how the built-in styles get on the page: as constructed style sheets that come after the page's, no longer as two `<style>` elements before them. Where a rule of the page and a rule of the library are equally specific, the library's wins now and the page's won before. **That made one thing smaller for a reader:** the heading of a tooltip (the grid of names and the values on Distributions, the teams of the authors plugin) went from 14px with 4px below to 13px with 10px below, because `#vg-tooltip-element h2` stood in both sheets. The first measurement missed it: it took the tooltip of a year, which has no heading. The page's rule is `#vg-tooltip-element.htmseek-theme h2` now, which wins whatever the order (every tooltip has that class, in every theme: `charts.js` asks for it), and `test/browser/charts_library_test.rb` holds the heading's computed size and space in each theme. Measured again with a heading, on the tooltip and on a chart's frame, in each theme, every computed property of every element against `develop`: with that rule changed, three differ. The tooltip keeps line breaks in a value (`white-space-collapse: preserve-breaks`) and aligns the cells of a row at the top instead of the middle (both in the style of vega-tooltip 2.0.1; a value with a line break would now show it, and a row is one line high), and the `svg` of a chart has `vertical-align: bottom` (Vega 6.4.0; `charts.css` makes it a block, so nothing moves).
- **Each rule of the page for something the library styles too, and why it holds:**
  - `#vg-tooltip-element.htmseek-theme` (font, background, colour, border, radius, shadow, width) against the library's `#vg-tooltip-element`: wins by the class.
  - `#vg-tooltip-element.htmseek-theme td.key` (colour) against `#vg-tooltip-element table tr td.key`: wins, two classes against one.
  - `#vg-tooltip-element.htmseek-theme h2`: wins by the class, since this change; a tie before.
  - `#vg-tooltip-element tr` (grid, gap) and `#vg-tooltip-element table` (width): no more specific than the library's `table tr` and `table`, but those set other properties (border, border-spacing), so nothing is contested.
  - `#vg-tooltip-element td.key` and `td.value`: their `padding` wins over the library's `table tr td` by the class, and `font-weight` is contested by nobody. Their `max-width` and `text-align`, and the right `padding` of a key (4px), **lose** to the library's `table tr td.key` and `table tr td.value`, which are more specific, and lost before the update as well: a key is at most 150px wide and to the right, a value at most 300px and to the left, not as `shell.css` says. Left as it is here; it is for whoever works on the tooltips.
  - `.chart .vega-embed` (`shell.css`) and `.figure .plot .vega-embed` (`charts.css`): they match nothing, before and after, because Vega-Embed puts `vega-embed` on the element it is given, which is the `.plot.chart` itself and no descendant of it. The frame has the library's `display: inline-block`, and its width from `.chart { width: 100% }`, which no rule of the library contests while the actions menu is off (no chart of ours turns it on; with it, `.vega-embed.has-actions` would add its padding).
  - `.chart summary` hides what only the actions menu would bring; `.figure .plot svg { display: block }` is contested by no rule of the library.
- **`INLINED` after the update.** semver is 7.8.6 now; fast-json-patch is still 3.1.1 (told from the code: every line of 3.1.1 is in Vega-Embed's file, and what 3.1.3 of this month added against reaching inherited properties is not; no advisory names it, and it runs only for the `patch` option of Vega-Embed, which nothing of ours sets). **New:** d3-delaunay 6.0.6 (Vega's voronoi needs it; it came with the update) has delaunator 5.1.0 and robust-predicates 3.0.3 inside its own file, where 6.0.4 imported them. The build found it, because it now stops at a dependency that a built-in package names and that esbuild read no file of, unless `INLINED` or `ABSENT` (types, command lines, `tslib`) explains it. It asks that for each group of files built together, not for all of them at once: d3-array 3.2.5 has internmap inside its own file, which went unseen as long as Vega's file had an internmap from elsewhere (the older d3-array of vega-selections imports it). internmap 2.0.3 is in `INLINED` now, and the first line of `3d-force-graph.js` and its line in `LICENSES.txt` name it; nothing else of that file changed. A dependency that esbuild read and kept nothing of (d3-format for the Graph tab, which d3-scale imports for a function the graph does not call) is no finding.
- **What a reader sees.** Eighteen charts were drawn as SVG before and after, in the light and the dark theme: the eight of the fixture's collection, one for each kind the crew can choose (years as bars, years as lines for two subjects, entities, terms, where they appeared and topics), four with an axis that has no span, and one with large numbers and dates. None is byte for byte the same, and every difference is one of these:
  - `role="graphics-object group"` where it was `role="graphics-object"` on each group of marks (Vega 6.4.6, for screen readers that do not know the first). Nothing to see.
  - `stroke-miterlimit="4"` on the root where it was `10` (Vega 6.3.0; 4 is what SVG has by itself). A line that turns by more than 151° at a point gets a cut corner instead of a spike up to five times the line's width. In the crew's two-subject lines that is a sharper peak drawn blunter; the points on top of the line cover it.
  - The clip of a bar of length zero is a `<rect>` of height or width 0 where it was a `<path>` around the same empty area (the rounded end is no longer asked for where a bar has no length; Vega-Lite 6.5.0 changed where `cornerRadiusEnd` applies). The clips of all other bars are the same. Nothing to see.
  - A chart of a width of its own is 1 or 2 pixels wider, and in a chart as wide as its container the plot is 1 pixel narrower (Vega 6.4.4 counts the line of an axis to its size), so marks and labels sit up to half a pixel further left. The chart with the legend above the two-subject lines is 4 pixels higher, the legend that much further from the plot (Vega 6.3.0 measures strokes and places legends anew; which of the two it is was not traced).
  - `vertical-align: bottom` in the `style` of the `svg` on the page, see above.
- **Not changed by this: an axis without a span.** `0.000000` and `5.000000` are still what d3-format 3.1.3 writes, and 3.1.3 is the newest. **The crew can reach it**, other than was said above: its bars for the years of one subject are all zero when the documents about that subject have no year while others of the collection have one (`Timeline#rows`), and then the count axis is labelled `0.000000`. A format of its own for that axis in `lib/htmseek/crew/vega.rb` (`format: "d"`) would end it; it changes the specifications in the recordings, so it is a step of its own.
- **What else the new versions change that HTMseek uses**, read from the release notes: the interpreter makes a regular expression anew for each row and refuses more property names and arguments (6.4.0, 6.4.4 to 6.4.6; our expressions are Vega-Lite's own and a few of `public/js/observatory`); Vega-Embed 7.5.0 no longer lets a specification loosen `ast` or `actions` through `usermeta.embedOptions`, which is what the page wants; Vega-Lite 6.5.0 sizes a chart of `width: "container"` with a ResizeObserver of its own, beside which `charts.js` keeps its own (the drawer's width); `tickMinStep` of the crew's count axis is "handled correctly" since 6.3.0 and gives the same ticks in every chart drawn here.
## Tooltips that a large pointer does not cover (issue 98, point 5)

The owner uses a very large pointer. A tooltip a few pixels under the hot spot, which is where the browser puts a `title` and where the picture of the Graph tab and Vega put theirs, is covered by it. The mockup `htmseek_mockups/tooltips.html` is what was built.

- **Two kinds.** A tooltip of a thing of the page stands above the thing (`public/js/tips/anchored.js`, our own: for the mouse and the keyboard's focus, it stays while the pointer is moved onto it, Escape, `aria-describedby`). Where there is no thing, on the canvas of the Graph tab and on the marks of a chart, it follows the pointer (`public/js/tips/following.js`, the library float-tooltip, imported when the first one is shown) and goes above the hot spot or under the pointer's foot. **The library's own placing ("as shipped", 21 px under the hot spot) is not offered.**
- **Where a tooltip goes is one pure function for each kind** (`public/js/tips/place.js`: `beside`, `clear`): boxes and the pointer's height in, a place out. Above needs no height: an arrow reaches down and to the right of its tip. **The rule (rework of pull request 112):** there is a box the tooltip must not touch (the arrow; for a tooltip of a thing, the thing and every arrow whose hot spot is on it), and the window has four rooms around it. (1) The first room, in the order of preference, that holds the tooltip as it is. (2) When none does, it is **made to fit**: the room that shows the most of it once it is as narrow as that room, with `max-width` and `max-height` of the room, measured and seated again; `#tip` scrolls what still does not fit, the one that follows is cut off. (3) When a large thing with its arrows leaves no room of 120 by 40, only the arrow where it is now is kept clear (`apart`), and the tooltip is placed again as the pointer moves. (4) Over its thing only when no mouse brought it. **The mockup put the tooltip over the thing when there was room neither above nor below, and the first version here did so in a small window: both were under the pointer.** `test/htmseek/tips_test.mjs` holds the rule over windows from 1440 by 1000 down to 640 by 400, pointers from 16 to 160 and three sizes of tooltip: inside the window, and under no pointer.
- **The pointer's height is the browser's (`localStorage`, key `htmseek-pointer`), not a setting of the installation and not a column of the account.** It says how the computer in front of the reader is set up: the same person has another pointer at another desk, and a visitor without an account has one too. The server never hears of it. **A cookie, as the theme has, was not taken**: the server has no use for it, and it would go with every request. It is 32 px until it is set, which clears the arrow of macOS, Windows and the Linux desktops as they come; the mockup had 24. **The height is kept in device pixels** (`{ device, place }`; CSS pixels times `devicePixelRatio` when it is set, divided by the ratio of the moment when it is used): the system's pointer does not get larger with the zoom of the page, so a height in CSS pixels that was matched at 200% cleared half the pointer at 100%. What results is held between 16 and 320 CSS pixels (twice what the slider offers: set at 200%, used at 100%). A value of the first form (`{ size }`) is taken to have been set at the zoom of the first read and written back in the new form. Until a height is set it is 32 CSS pixels at any zoom, since nothing is known of the screen.
- **It is changed on a page of its own, Preferences (`/preferences`), open to everybody, with an entry in the rail.** Settings is for administrators and is about the installation; a section there would have hidden it from everybody else. The page draws a stand-in pointer of the set height at the real one, and has one tooltip of each kind to try.
- **Nobody writes a `title` attribute.** A view says `tipped(:span, text) { … }` (`TipsHelper`), a script `tipped(element, text)` (`public/js/tips.js`); both give `data-tip`, and one listener on the document shows it, so what is drawn later, by Turbo or by a script, needs nothing more. `test/htmseek/no_title_test.rb` reads the sources and fails for a new one; it names what it cannot see. `<iframe title>` and the element `<title>` are names and stay allowed.
- **Nothing that the Tab key stops at stands in a link or a button**: `test/support/nested_stops.rb` looks at every page that a test of a controller renders, since `tipped` cannot see what its element will stand in. **A time ago (`ago`) is no stop of the Tab key any more**: there is one in every row of the tables of Jobs and of a source, and two stood in the tiles of Jobs, which are links. Its exact time is the tooltip for the mouse and stands in its text, unseen (`span.sr`), for a screen reader. Rejected: moving the tooltip to the row's link, which says something else.
- **A tooltip that says what a control will do stands in the page all the time** (`standing: true` of the scripts' `tipped`, `public/js/tips/said.js`): a hidden element for each such text, which the control names with `aria-describedby` whether the tooltip shows or not, as a `title` did. So treated: removing a page of Ask (`ask/earlier.js`), taking a part of the search away (`search/trail.js`), the three kinds of button that narrow the search (`search/tabs/results.js`, `search/tabs/graph.js`) and "Close (Esc)" of the drawer. No view of the server has such a tooltip. Rejected: putting it into `aria-label`, which would replace the visible text of the buttons that have one.
- **The way to a tooltip is a corridor, not a time.** A tooltip below its thing begins a pointer's height under it. While the pointer is in the outline around the thing and the tooltip (`between` of `place.js`) the tooltip stays, however long; outside it the 220 ms are counted once and not begun again with every move. Another thing with a tooltip on that way shows its own only when the pointer rests on it for 450 ms, or the tooltip one is moving to would be replaced on the way.
- **Escape takes both kinds away, and where one shows the other goes** (`public/js/tips/one.js`).
- **A tooltip goes when its thing cannot be seen**: scrolled out of what it scrolls in though still in the window, or hidden where it is (`seen` of `anchored.js`: `checkVisibility()` and the boxes of the ancestors that cut off).
- **Turbo's copy of a page has no tooltip in it** (`turbo:before-cache` takes both away; what was showing is shown again when the page was only drawn anew), a copy of `#tip` that comes with a page is removed, and the library's element is made anew for a new body.
- **An element with a tooltip is a stop of the Tab key**, or the keyboard could not ask. Left out are those that say the same where the keyboard does come to (`reach: false`): the strip of up to 500 bands of a source's page, the parts of a bar that is one `role="img"` with all of it in its label, a name inside a button, the robots of the crew's picture.
- **A tooltip that only repeats the accessible name is not tied with `aria-describedby`**: a screen reader would say "Closer" twice.
- **The anchored tooltip is in the top layer (`popover="manual"`)**, so it is above a dialog too, which no `z-index` is. The one that follows the pointer is the library's element, a child of `body`, where only the window cuts it off: inside the picture (`overflow: hidden`) it would have been cut at the picture's edge.
- **The card of a citation in an answer is that tooltip too** (`ask/popover.js` is now a few lines), so it stands above the citation and no longer below it. Below it was covered by the pointer; above it covers the lines before the cited statement.
- **Escape takes a tooltip away and is passed on.** The drawer's Close button says "Close (Esc)": one press closes the drawer and the tooltip, not two.
- **Charts: Vega's tooltip handler is ours** (`teller` in `public/js/charts.js`) and `vega-tooltip`, which is inside the Vega-Embed file, is no longer used: its element `#vg-tooltip-element` is never made, so the rules for it in `shell.css`, with what the section on the Vega update says of their specificity, are gone, and the browser test of the heading's size (`charts_library_test.rb`) holds the page's own tooltip to it instead. The first tooltip of a chart fetches `float-tooltip.js` and the chunk it shares with the graph, not the graph. What a mark says is what it said: the field called "title" heads it, the others are lines.
- **The page that is exported (`lib/htmseek/graph/template.html`) knows no setting**, being a file on its own: its tip goes above the hot spot, or left of it when there is no room above, which are the two places an arrow of any size leaves free; it is made to fit into the one of the two that shows more of it; and only with the hot spot in the upper left corner it goes to the corner farthest from it, which an arrow of unknown size may still reach.
- **`/js/plugin.js` is unchanged.** `data-tip` on an element of a plugin already works, since the listener is the document's; it is not part of the plugin API until `tipped` is exported there.

## Step 7.1: the plugins become gems (the pilot: htmseek-web)

The owner's decision: six gems, each in a public repository of its own, `MadBomber/htmseek-<name>`. The web plugin went first, so that the pattern can be read before the other five follow it. None is released: Bundler fetches a gem from its repository.

- **A plugin gem is a line in the group `plugins` of the `Gemfile`, and `Gemfile.lock` names its revision.** So a checkout says which version of each plugin it was tested with, CI has the same, and an installation gets the plugins with `bundle install`, as it got them with `git pull` before. The design of 2.1 had refused `gem ..., path:` lines because builders side by side would all change `Gemfile.lock`: now a plugin is changed in its own repository, and the lock changes by one line when the application takes the new revision on purpose (`bundle update htmseek-web`).
- **Bundler finds the gems, `Htmseek::Plugins` loads them.** The design of 2.1 had `Bundler.require` load the entry file. It does not: the group `plugins` is none of those that Rails asks for, so no plugin is required before `Htmseek::Plugins.load`, and `HTMSEEK_PLUGINS` still decides. An entry there is a folder, as before, or the name of a gem of the bundle. Without it the plugins are `plugins/` and every gem of the bundle whose name is `htmseek-<name>`. The tests still run with any set and with none.
- **A gem that is left out is taken from where Ruby looks.** Bundler puts the `lib` of every gem there. `Plugins.load` removes those of the plugin gems that it does not load, so with the core alone no code can require a real plugin's library, and a folder that `HTMSEEK_PLUGINS` names is never mixed with the gem of the same name in the bundle. That is what lets a checkout of a gem be tested in an application whose bundle has that gem too.
- **An installation's own gems are in `Gemfile.plugins`, which is not tracked**, and then Bundler writes to `Gemfile.plugins.lock` (the `lockfile` word of the Gemfile, Bundler 4), begun as a copy of the tracked lock. Without that, Bundler would write a third party's gem into the tracked `Gemfile.lock`, and every `git pull` would meet a changed file. A folder in `plugins/` or in `HTMSEEK_PLUGINS` needs none of this, as before. Not chosen: an own Gemfile named by `BUNDLE_GEMFILE`, as `Gemfile.local` is for the checkout of htm: it has to be set for every command, and a command without it runs without the plugins and says nothing.
- **A gem's own tests are in its repository and run in a checkout of the application**, which is no gem: `bin/rails "htmseek:test:plugin[folder]"` for its own tests, `htmseek:test:source[name,folder]` for a source's set with the source from that folder. The gem's `Rakefile` calls them with `HTMSEEK_APP`, and its CI checks the application out at `develop`. What runs is decided here, in one place for six gems. The runs have the application's `lib` in `RUBYLIB`: a test that needs no Rails requires `htmseek/contracts` by its name before anything is loaded.
- **The tests in `test/plugins/installed/<name>` stay here and need the gem in the bundle.** What they shared with the plugin's own tests (the made-up website of `web_case.rb`) is in the gem's `test/`, which is among the gem's files for that reason, and is required from `Htmseek::Plugins.home("web")`.
- **The whole suite no longer runs a gem's own tests; the source's set does**, for the revision that the lock names (`PluginSets.own`), and so does CI's job for the set. The names test and the test that no plugin asks the network by itself read every plugin gem of the bundle, whatever `HTMSEEK_PLUGINS` says: a change of the core that takes a name from a gem fails in the application's own gate.
- **What a plugin lacks is said without naming a folder**: "Install htmseek-files (docs/managing/plugins.md says how)". The sentence had named `plugins/` as the only place.
- **The history went with the code** (`git filter-repo` on `plugins/web` and `test/plugins/web`): the gem's repository begins with the plugin's commits.
- **Known, and left for the gems that need it:** `Contracts::Names` takes the plugin's name for the address of its scripts from the name of its folder, which is `htmseek-<name>-<revision>` for a gem of the bundle. `htmseek-web` has no scripts. The tests that read `plugins/*/public` and `plugins/` as text (`focus_test`, `raw_queries_test`), RuboCop and ArchSpec read folders only; a gem is linted in its own repository, with the application's RuboCop.
||||||| 9ae9f9a
