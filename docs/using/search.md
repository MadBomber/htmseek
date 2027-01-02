# Search

Search with words, or narrow all documents down without any. Both at once works too.

![A search for compost, narrowed by the tag compost: four documents, the column of counts on the left, the steps above the results](../images/search.webp)

## Words

Type words into the field above the results and press **Search**. A document is found when it has **all** of your words. Word forms count: *worms* also finds *worm*.

The line below says how many documents match: *8 of 20 documents*.

The words are looked for in the titles and the texts of the documents. They are **not** looked for in what is only noted beside a text, such as who wrote it or where it appeared.

### Names

What has your words for its name is offered above the results, under **Found by the name**: an author, a journal, a tag, or something that the models found in the texts. So a search for *kyle* offers *Authors: Kyle W Bartsch 1*, also when no text has the word.

Click one to see its documents. The name then takes the place of your words, and whatever else narrows the search stays. The number says how many documents that gives.

- Up to six names are offered, and at most two of one kind. For more, use the lists in the column.
- Capitals and accents do not matter. The beginning of a word is enough from three letters on, when nothing has the whole word.
- Of more than eight words no name is looked for.

## Narrowing it down

The column on the left counts what the documents found have in common. It has a section for each kind of thing, and all sections are closed at first. Click the name of a section to open it, and again to close it. A section stays as you left it while you search, until the page is loaded again. A section in which you chose something says so, also when it is closed: *1 chosen*.

**The number beside a line is how many documents are left when you click it.** Click the line to narrow the search by it. Click it again to take that back.

| In the column | What it is |
|---|---|
| Years | a bar for each year. Click one, drag over several, or type **From** and **To** and press **Set** |
| A list for each facet | what a source says of its documents, such as their folder or author |
| A list for the tags of a source | the tags that somebody wrote into the documents |
| A list for each kind of name | the entities that the models found, such as organizations and places |

**More**, under a list, shows the lines that did not fit, with a field to find one.

Two rules decide what several choices mean:

- **Two values of a list where a document can have several**, such as two tags, find the documents that have **both**. The search gets narrower.
- **Two values of a list where a document has only one**, such as two folders, find the documents that have **either**. The search gets wider. The numbers in such a list are those of each line alone.

**none**, the last line of a list, stands for the documents without a value there. It follows the same two rules:

- In a list where a document has only one value, *none* and a folder find the documents of that folder and those without one.
- In a list where a document can have several, *none* and a tag find nothing, as no document has both.

A chosen *none* stays in the list, so you can click it again to take it back. **More** and the Distributions tab have it too.

### On a phone

On a narrow screen the column is behind the button **Narrow**, to the right of the number of documents. The button is at the same place in every tab.

1. Press **Narrow**. The column takes the place of the tab.
2. Choose as many lines as you like. The number of documents above the column follows.
3. Press **Close**, which stays in sight above the column, or ++esc++ on a keyboard. You are back where you were in the tab.

**Narrow (2)** says that two choices narrow the search already. Your words are not counted.

## The steps above the results

Everything that narrows the search stands above the results, in the order you added it: your words in quotation marks, then each choice.

- The **×** on a step takes it away.
- **Start over** takes all of them away.
- The browser's Back button undoes the last step.

The address holds the whole search. Copy it to keep it or to share it.

## The results

With words, the best matches come first. Without words, the newest. **Best first**, **Newest first** and **Oldest first** change the order.

Each result has:

- its title, which opens the document in [the drawer](drawer.md);
- a line with what its source says of it and its date;
- a passage of its text, with your words marked;
- small buttons with its tags and names. Each narrows the search by it.

A page has 25 results, as the setting *results_shown* says.

When a list is long, a line **Narrow further** above it suggests what would divide it well. The collection of this manual was too small to show it.

## Close in meaning

A model on your computer also looks for documents that say something similar in other words. What it finds comes a moment later, in a part of its own below the results: **Close in meaning**, with the number of documents.

![A search whose words no document has: "Nothing matches all of that", and below it two documents that are close in meaning, with the button "Take them in"](../images/close.webp)

It appears below results as well as when no document has your words. When nothing else is close enough, the part is left out.

**Take them in** makes them part of the search. That can bring more documents than were listed: all that are close enough, and those with a name that your words name. How many results there are then stands beside the button, a moment after the list. "At least" stands before the number when there are more than can be counted. When the number cannot be had, the page only says that it can be more.

When no document has all of your words, the page says **Nothing matches all of that**, and what is close in meaning is all you get.

The setting *search_by_meaning* switches this off. *meaning_from* says how close a document has to be.

## People

Below the column, **People** lists who wrote the documents that match, each with a number, and has a field to find somebody. This panel comes from the plugin `htmseek-authors`; see its [manual](https://github.com/MadBomber/htmseek-authors/blob/main/docs/manual.md).

## When nothing useful comes

- **Nothing matches all of that:** use fewer words, or take a step away above the results.
- **Few results:** look under *Close in meaning*.
- **Too many:** narrow by a line of the column.

## Limits for visitors

Who is not signed in can make 20 searches by meaning in 5 minutes, and 300 steps of any kind. The settings *visitor_searches* and *visitor_steps* change that.
