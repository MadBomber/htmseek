# HTMseek

![Atlas, his body a chromosome, carries a globe of linked knowledge](images/logo.svg){ width="200" align=right }

HTMseek reads documents from the places you name, such as a folder of notes, and lets you search them. Language models on your own computer read each document and note what it says, what it names and what it is about. You then narrow a search by any of these, see what the documents share, and ask questions that are answered with sources.

It runs on your own computer. Your documents leave it only when a source has to fetch them from the network.

This manual is for the person who uses HTMseek. Its pictures show a made-up collection of twenty notes about a kitchen garden.

![The Start page of a collection: a field for words, the documents by year, and lists of folders, authors, tags and organizations](images/start.webp)

## Where to begin

| You want to | Read |
|---|---|
| set HTMseek up | [Installing on a Mac](running/installation.md) |
| make a first collection and search it | [A first tour](tour.md) |
| know what the words mean | [What is in HTMseek](concepts.md) |
| look something up on a page | the pages under *The pages*, in the order you meet them |
| know why it takes so long | [What takes long](running/time.md) |
| mend something | [When something goes wrong](running/troubleshooting.md) |
| know what does not work | [Not built, or known to be broken](running/known.md) |

## Three things to know first

**It knows only what is in it.** HTMseek holds what your sources brought, and nothing else. Few documents about something means that your sources have few.

**Models did the reading.** Statements, names, tags and answers come from language models. They are mostly right and sometimes wrong. Everything leads back to its document, so read the source before you rely on a statement.

**The first reading is slow.** A model works on each document for seconds to minutes, one document at a time. A large source takes days the first time. You can search what is stored from the first minute.

## The core and its plugins

HTMseek has a core and six plugins. The core is the pages and the search. A plugin brings a kind of source, such as folders or websites, or a subject, such as medicine. This manual describes the core. Where a page shows something a plugin brought, it says so and leads to that plugin's own manual. [Plugins](managing/plugins.md) lists all six.
