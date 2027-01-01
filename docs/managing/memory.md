# Memory and its health

All that was read is kept in a memory called HTM. Models make small mistakes: two tags for one idea, the same statement twice. **Memory** in the rail helps you find and mend them. It needs an [account](accounts.md).

You do not have to do anything here. HTMseek works without it.

The page has four parts: **Caretakers**, **Health**, **Life so far** and **Robot notes**.

## Caretakers

![The Memory page: six caretakers with their numbers of cases, and a case of the tag curator with two tags, A and B, and the robot's proposal](../images/memory.webp)

HTM has six robots that keep a memory tidy. Here each one only proposes. Nothing changes until you apply it.

Opening the page starts their search. The line at the top says how many cases wait. **Look again** searches anew.

| Caretaker | Looks for |
|---|---|
| Tag curator | two tags for one idea: a plural, another spelling, the same term in two places |
| Consolidator | memories that say the same thing in other words |
| Contradiction detector | memories about one subject that cannot both be true |
| Entity curator | two records of one real thing: an abbreviation, a synonym |
| Archivist | old memories that nobody has asked for in 90 days |
| Profile keeper | new memories about people and things that have a profile |

In the picture, taken after the first reading of the twenty notes, the tag curator has 8 cases, the consolidator 3 and the contradiction detector 190. The other three have none. The numbers move with every document: with one long note more, the consolidator had 144 cases and the contradiction detector 357.

### Working through a case

1. Choose a caretaker. Each case shows two sides, **A** and **B**, with the documents they rest on.
2. Press **Ask the robot**. It proposes something and says why. In the walk for this manual that took 8 seconds.
3. Read what the proposal would change.
4. **Apply…** asks once more, and then changes the memory. **Dismiss** puts the proposal away and changes nothing.

The list of the caretakers takes the arrow keys: ++arrow-down++ chooses the next one, ++arrow-up++ the one before.

What you applied is listed under **Applied since the app was started**. The list says for each change whether it can be undone. A merge of two tags *cannot be undone*.

!!! warning "The robot suggests, you decide"
    A language model wrote the proposal. Read it before you apply it, most of all when the change cannot be undone. Before a long session, make a [backup](../running/operations.md#backup).

Only a merge of two tags was applied for this manual. The other caretakers' changes, and undoing one, were not tried.

The contradiction detector finds very many cases in a small collection, and most of them are none. Leave it for last.

## Health

![The Health part of the Memory page: findings in groups, each with what it means and what you could do](../images/memory-health.webp)

Health shows what an inspection of the memory found, in groups: what is worth doing something about, **Good to know**, and **In order**. Each finding says what it means and what you could do.

Below the findings, **What a memory has** says which share of the documents and of the propositions has a vector, links, tags and entities. A chart shows how close each memory is to its nearest. **The numbers as a table** under it has a line for each bar.

Three things to know when you read it:

- *Memories belong to no document* counts what something else than HTMseek wrote into the namespace of this collection, as the `htm` command can. No search finds them. [Memories of the htm command](sources.md#memories-of-the-htm-command) says how to bring them in.
- *Propositions name no entity* is a large number in a General collection, because only five kinds of names are looked for.
- *The index of the vectors is damaged* concerns every collection and says what to run. *Another collection stands before this one in the index of the vectors* is no damage: a small collection beside a large one is compared in a slower way.

## Life so far

Life so far shows what was stored when: documents, propositions, entities, tags and recalls, each as a row over time. **The numbers as a table** under the chart says how many, for every five minutes in which something was stored.

**What was asked** lists the searches that the crew's librarian made for your questions, and what each got. Below it, the page counts how many memories were ever recalled, and names those recalled most.

## Robot notes

Answers that were kept in [Ask](../using/ask.md) are stored here, apart from the documents. Below them are the questions the crew worked on.
