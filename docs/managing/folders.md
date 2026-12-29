# Folders

!!! warning "What is attached is published"
    Every file in the folder, and in all folders below it, that has a listed ending goes to the models. In a public collection, visitors can find and read it. Attach only what may be read by everybody who sees the collection.

A folder of notes and papers can be a source: its Markdown, plain text and PDF files are read into a collection. The folder is on the computer that runs HTMseek, or on a disk that is mounted there. Attaching one is for administrators; what holds for all sources, such as overlapping, readings that miss too much and forgetting, is under [Sources](sources.md).

## Add a folder

1. Open **Sources**, press **Attach a source** and choose **Folder**.
2. Give it a name, and under **Folder** its full path, such as `/home/me/notes`. Whether the folder is there is not checked yet: if it is not, the first reading says so.
3. Choose how often to read it and how many new files to take each time. Press **Add and read it**.

Markdown and text are read before PDF files, and small files before large ones. Files that are sure to fail, such as empty ones, come last. The others come with the next readings.
<!-- STOPGAP(6.2A): files that failed last time are to come last, once the core tells a source -->

<!-- STOPGAP(6.2A): say "every 5 minutes" once a folder can be read that often -->
The folder is looked at once a day, or as often as every 6 hours if you choose that, and whenever you press **Read now**. A reading compares the size and the time of change of each file with what it knew, so it takes moments when nothing has changed.

## What is read

| | |
|---|---|
| Files | those ending in `.md`, `.markdown`, `.txt`, `.text` or `.pdf`, in the folder and all folders below it; see [Settings](#settings-of-one-folder) for other endings |
| Left out | hidden files and folders (their names begin with a dot), folders named `lost+found`, and links. No link is followed, so nothing outside the folder is read |
| Encodings | UTF-8, UTF-16 and Latin-1 |
| Size | files up to 100 MB; of text no more than 10 MB |
| How much | at most 50,000 files and 10,000 folders, 32 folders deep, 200,000 names in all. A larger folder is not read at all; attach folders within it |

Names with accents are written the same way (composed, NFC) on macOS and Linux, so the same folder gives the same documents on both. On Linux two names that differ only in how their accents are written count as one: neither is chosen, and the reading says so.

One reading takes at most about 25 MB of text and 10 minutes, and half as much again for files changed since the last reading. The rest is reported as *left for the next reading*.
<!-- STOPGAP(6.2A): the core's own budget of a reading takes this place -->

Each file is one document of this folder. The same name in two folders is two documents. A file that is renamed or moved is one deleted and one new.

### Title, date, author and tags

A Markdown file may begin with a head of YAML between two lines of dashes:

```markdown
---
title: Ferns in shade
date: 2026-03-04
author: Ann Lee
tags: [plants, shade]
---
```

| Of a document | Comes from |
|---|---|
| Title | `title` in the head, else the first heading, else the name of the file |
| Date | `date` in the head. Without one the document has no date, unless you set **File dates** |
| Author | `author` or `authors` in the head |
| Tags | `tags` in the head. They are tags of the document: the search has a column **Tags** for them, and `plants/shade` is `shade` below `plants`. A tag that you take out of the file goes at the next reading. Files that were read before HTMseek knew such tags get them without being read again, some minutes after it is started; `bin/rails htmseek:tags` does it at once |

The text is shown as it is written, Markdown signs included. A head that cannot be read is left in the text. Text files and PDF files have their file name as title, and no author.

You can narrow a search by **Folder**, the folder a file is in below the one you attached, and by **Author**.

## PDF files

PDF files are read with the program `pdftotext`, which is part of [Poppler](https://poppler.freedesktop.org). Install it on the computer that runs HTMseek:

```bash
brew install poppler          # macOS
sudo apt install poppler-utils  # Debian and Ubuntu
```

Without it each PDF is reported as *pdftotext is not installed*. Once it is installed they are read at the next reading. Markdown and text files are still read, but for now each PDF that fails also takes one of the *New files each time*.
<!-- STOPGAP(6.2A) -->

A scan is a picture of a page. It has no text, and HTMseek does not recognise letters in pictures.

## Files that are not read

A reading reports the files it could not keep as failed, with the reason: *no text in it*, *it is not a text file*, *it is larger than 100 MB*, *pdftotext cannot read it* (a damaged or locked PDF) or *it may not be read* (the account that runs HTMseek lacks the right). The contents of a file are never part of a message.

<!-- STOPGAP(6.2A): skipped files will be remembered and not asked for again until they change -->
They are tried again at every reading, and until the core remembers them each uses up one of the *New files each time*. With many such files raise that setting, or take them out of the folder. A file that has lost its text, such as a note that was emptied, **keeps its old text** in HTMseek for now. Delete the file to have it forgotten.
<!-- STOPGAP(6.2A): then an emptied note is withdrawn -->

## When nothing is taken for deleted

If a folder inside the attached one may not be read, or is an empty folder on another disk (a mount with nothing on it, also one that is always empty), HTMseek cannot know what is gone there. Then **nothing in the whole source is forgotten**, however long that lasts. You see it at the source: the reading reports the folder by name, such as *shut/: this folder may not be read (EACCES), so nothing of this source is taken for deleted*. Give the right to read it, or move it out of the attached folder. A folder named `lost+found` is passed over and does not do this.

A file that is replaced while it is being read is not taken for deleted; it is read at the next reading. One with a second hard link may fail on macOS with *it has another name elsewhere*.

## Changed and deleted files

A folder starts with other choices than PubMed: a changed file **replaces** its old text, and a deleted file is **forgotten**. Under **Change** you can choose to keep versions, or to keep what was deleted. See [when a document changes, or is deleted](sources.md#when-a-document-changes-or-is-deleted).

When the folder is not there, such as a disk that is not mounted, the reading fails and nothing is changed.

A disk mounted **inside** the folder is different. If it is not mounted, what is left is an empty folder, or none, and HTMseek cannot tell that from files you deleted: they are forgotten, without a question when they are half of the source or fewer, or the source has fewer than ten documents. Only an empty folder that is on another disk than the attached one is recognised, and nothing is then taken for deleted. Attach such a disk as a source of its own, or choose to keep what was deleted.

A file is seen as changed when its size or its time of change differs, to the nanosecond. A change that keeps both is not noticed.

## Settings of one folder

| Setting | Default | Meaning |
|---|---|---|
| New files each time | 200 | how many new files one reading takes |
| Endings | `md, markdown, txt, text, pdf` | which files are read. `md` and `markdown` are read as Markdown, `pdf` as PDF, the others as plain text. Besides these only `rst`, `org`, `adoc`, `asciidoc` and `tex` can be added; with any other ending the folder is not read. A file whose ending you take out counts as deleted |
| Largest MB | 100 | larger files are not read |
| File dates | no | gives a file that names no date the day it was last changed |

## Which folders may be read

**Set `HTMSEEK_FILES_ROOTS`** on every installation that others can reach. Without it an administrator of HTMseek can attach any folder that the account running it can read, apart from those below. Name the folders in the environment, separated by `:`, and restart:

```bash
HTMSEEK_FILES_ROOTS=/srv/notes:/home/me/papers
```

Then only these folders and those below them can be attached or read. **An empty value, or one of only `:`, counts as not set and allows everything.** Write a path as you wrote it there: when you add a source it is judged by its words, and at every reading by where it really leads. The Docker image allows `/data/files` only; mount your folders below it.

Whatever the variable says, these are never read, and no folder that holds one of them:

- HTMseek's own folder, with its keys and databases;
- any hidden folder, or one inside it, such as `.ssh`;
- `/etc`, `/root`, `/proc`, `/sys`, `/dev`, `/run/secrets`: the system's settings, secrets and environment;
- `/var/lib`, `/var/db`, `/var/log`, `/opt/homebrew/var`, `/usr/local/var`: databases and logs.

## Safety

- Without `HTMSEEK_FILES_ROOTS`, folders of application data and mail can be attached, and every `.txt`, `.md` or `.pdf` in them is then published to the collection.
- **Do not attach a folder that people you do not trust can write to.** What they put there is read by the models and shown.
- A hard link cannot be told from a file: one in the folder gives away a file from elsewhere on the same disk.
- `pdftotext` reads PDF files that nobody has checked, with the rights of the account that runs HTMseek. Keep Poppler up to date.
- Signed-in users who can open the **Sources** page see the folder's path on the server.
