# Memory

All that was read is kept in a memory called HTM. Models make small mistakes: two tags for one idea, one disease under two names. This view helps you find and mend them. It needs an [account](accounts.md).

You don't have to do anything here. HTMseek works without it; tidying makes it better.

## Caretakers

![A caretaker's proposal](../images/memory.webp)

Six caretakers each look for one sort of trouble. Opening the view starts the search. Most take seconds; the two that compare every memory with the others take about a second for every 250 memories, and stop after 20,000 of them or three minutes. The page says so then, and **Look again** goes on with the older ones, until the server is started anew.

| Caretaker | Looks for | If you apply it |
|---|---|---|
| Tag curator | two tags for one idea | the memories move to one of them |
| Consolidator | memories that say the same | the better one is kept, or a new wording with all the facts |
| Contradiction detector | memories that can't both be true | the outdated one is retired, or the conflict is noted |
| Entity curator | two records of one real thing | one stands for both, or they are noted as different |
| Archivist | old memories nobody asked for | a group is replaced by one digest |
| Profile keeper | news about things with a profile | one line of the profile changes |

### Working through a case

1. Choose a caretaker and look at the two sides, **A** and **B**.
2. Press **Ask the robot**. After about ten seconds it proposes something and says why. Clear cases say **See what HTM would do** instead; those are decided by a rule.
3. Read **If you apply it**. It lists every change and whether it can be undone.
4. **Apply…** asks once more, then changes the memory. **Dismiss** leaves the case on the list. If the robot wants to leave things as they are, **Agree and close the case** takes it off.

!!! warning "The robot suggests, you decide"
    Asked about the same two tags twice, it once kept A and once kept B. It is good at seeing *that* two things are the same, less good at choosing between them. Check especially when the change can't be undone.

| Change | Can it be undone? |
|---|---|
| Merge entities | yes |
| Retire an outdated memory | yes |
| Merge memories | in part: the retired one comes back, the kept one keeps its new wording |
| Replace by a digest | in part: the memories come back, the digest stays |
| Merge tags | no |

**Undo** is in the list *Applied since the app was started*. After a restart of the application that list is empty, so undo soon. Before a long session, make a [backup](../running/operations.md#backup).

**Where to begin:** the entity curator. One name for one thing improves the Knowledge view, the charts and the answers at once. The contradiction detector finds thousands of cases, and most of them are none; leave it for last.

## Health

What an inspection found, in three groups: worth doing something about, good to know, and in order. Each finding says what it means and what you could do. Some of the remedies need HTM's own tools and somebody who knows them. If it says that the index of the vectors does not find what is there, see [Troubleshooting](../running/troubleshooting.md).

## Life so far

What was stored when, and what was asked. Click a question to search for it again.

## Robot notes

Answers that were kept in [Ask](../using/ask.md) are stored here, apart from the articles. **Forget** takes one out of use, and **Restore** brings it back. Below them are the questions the crew worked on.
