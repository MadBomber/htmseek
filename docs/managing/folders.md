# Folders

A folder of notes and papers can be a source: its Markdown, plain text and PDF files are read into a collection. The folder is on the computer that runs HTMseek, or on a disk that is mounted there. Attaching one is for administrators; what holds for all sources, such as overlapping, readings that miss too much and forgetting, is under [Sources](sources.md).

## Add a folder

1. Open **Sources**, press **Attach a source** and choose **Folder**.
2. Give it a name, and under **Folder** its full path, such as `/home/me/notes`.
3. Choose how often to read it and how many new files to take each time. Press **Add and read it**.

The newest files are read first. The others come with the next readings.

<!-- STOPGAP(6.2A): say "every 5 minutes" once a folder can be read that often -->
The folder is looked at once a day, or as often as every 6 hours if you choose that, and whenever you press **Read now**. A reading compares the size and the time of change of each file with what it knew, so it takes moments when nothing has changed.

## What is read

| | |
|---|---|
| Files | those ending in `.md`, `.markdown`, `.txt`, `.text` or `.pdf`, in the folder and all folders below it |
| Left out | hidden files and folders (their names begin with a dot), and links. No link is followed, so nothing outside the folder is read |
| Encodings | UTF-8, UTF-16 and Latin-1 |
| Size | files up to 100 MB; of text no more than 10 MB |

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
| Tags | `tags` in the head. They are kept with the document; they do not show as tags of the memory yet |

The text is shown as it is written, Markdown signs included. A head that cannot be read is left in the text. Text files and PDF files have their file name as title, and no author.

You can narrow a search by **Folder**, the folder a file is in below the one you attached, and by **Author**.

## PDF files

PDF files are read with the program `pdftotext`, which is part of [Poppler](https://poppler.freedesktop.org). Install it on the computer that runs HTMseek:

```bash
brew install poppler          # macOS
sudo apt install poppler-utils  # Debian and Ubuntu
```

Without it, Markdown and text files are read as usual, and each PDF is reported as *pdftotext is not installed*. Once it is installed they are read at the next reading.

A scan is a picture of a page. It has no text, and HTMseek does not recognise letters in pictures.

## Files that are not read

A reading reports the files it could not keep as failed, with the reason: *no text in it*, *it is not a text file*, *it is larger than 100 MB*, *pdftotext cannot read it* (a damaged or locked PDF) or *it may not be read* (the account that runs HTMseek lacks the right). The contents of a file are never part of a message.

<!-- STOPGAP(6.2A): skipped files will be remembered and not asked for again until they change -->
They are tried again at every reading.

## Changed and deleted files

A folder starts with other choices than PubMed: a changed file **replaces** its old text, and a deleted file is **forgotten**. Under **Change** you can choose to keep versions, or to keep what was deleted. See [when a document changes, or is deleted](sources.md#when-a-document-changes-or-is-deleted).

When the folder is not there, such as a disk that is not mounted, the reading fails and nothing is changed.

## Settings of one folder

| Setting | Default | Meaning |
|---|---|---|
| New files each time | 200 | how many new files one reading takes |
| Endings | `md, markdown, txt, text, pdf` | which files are read. `md` and `markdown` are read as Markdown, `pdf` as PDF, all others as plain text. A file whose ending you take out counts as deleted |
| Largest MB | 100 | larger files are not read |
| File dates | no | gives a file that names no date the day it was last changed |

## Which folders may be read

An administrator can name any folder that the account running HTMseek can read. To limit that, the person who runs HTMseek names the folders in the environment, separated by `:`, and restarts:

```bash
HTMSEEK_FILES_ROOTS=/srv/notes:/home/me/papers
```

Then only these folders and those below them can be attached or read.
