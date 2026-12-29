# Obsidian vaults

!!! warning "What is attached is published"
    Every note and PDF of the vault goes to the models. In a public collection, visitors can find and read it. Attach only what may be read by everybody who sees the collection.

A vault of [Obsidian](https://obsidian.md) can be a source: its notes are read into a collection, with the links between them, their tags and their properties. The vault is on the computer that runs HTMseek, or on a disk that is mounted there. A vault is read as a [folder](folders.md) is, and what that page says about which folders may be read, about safety, PDF files, sizes, files that are not read and deleted files holds here too. This page says what is different.

## Add a vault

1. Open **Sources**, press **Attach a source** and choose **Obsidian vault**.
2. Give it a name, and under **Vault** the full path of the folder that Obsidian opens, such as `/home/me/vault`. It is the folder that holds `.obsidian`; a folder without it is not read, and the reading says so.
3. Choose how often to read it and how many new notes to take each time. Press **Add and read it**.

Each vault is one source. A collection may have several, and other sources beside them: the search narrows by each under **Source**.

A vault is looked at every hour unless you choose otherwise, at the soonest every 5 minutes, and whenever you press **Read now**. Every reading opens every note, to see where its links lead now, so a large vault takes longer to look at than a folder of the same size.

## What is read

| | |
|---|---|
| Notes | every file ending in `.md`, in the vault and all folders below it |
| PDF files | as in a [folder](folders.md#pdf-files); a note that embeds one links to it |
| Left out | `.obsidian`, `.trash` and every other hidden folder; the folders of templates (see [Settings](#settings-of-one-vault)); canvases, pictures, sound, films and other attachments; drawings of Excalidraw (`*.excalidraw.md`); links of the file system, so nothing outside the vault is read |
| Empty notes | a note without text, or with properties only, is not kept |
| Size | a note up to 1 MB; a larger one is reported as *it is larger than 1 MB* and not read |

Comments (`%%…%%` and `<!-- … -->`) and the names of blocks (`^name`) are left out of the text.

| Of a document | Comes from |
|---|---|
| Title | `title` of the properties, else the name of the file. A first heading that says the same is left out of the text |
| Date | `date` of the properties, else `created` |
| Author | `author` or `authors` |

## Links

`[[Note]]`, `[[Note|words]]`, `[[Note#Heading]]`, `[[folder/Note]]`, the embed `![[Note]]` and Markdown links to a note or PDF of the vault, `[words](folder/Note.md)`, are links between documents. The **Graph** tab draws each as an arrow, with *link* or *embed* written on it, and the drawer of a note lists **Links to** and **Linked from**.

In the text a link reads as its words: `[[Note|words]]` as *words*, `[[Note#Heading]]` as *Note > Heading*. An embedded picture reads as its caption, if it has one.

A name is found as Obsidian finds it:

1. the path as it is written, from the top of the vault;
2. else the note of that name beside the linking note;
3. else, of all notes of that name, the one with the shortest path; among equals the one in or below the linking note's folder, then the first by the alphabet.

Large and small letters are the same, and so are the two ways of writing an accent. A path with `..` counts from the linking note, and a link that would leave the vault is no link. A link to a note that does not exist yet is kept and drawn once the note is there. A link in code, in a comment or in the properties is none, and neither is one of a note to itself. An alias does not name a note. A name with a sign that cannot be seen, with a part that begins with a dot, or with a part longer than 255 bytes names nothing. Of one note the first 1,000 links are kept; after the 1,000th the rest stay in the text as they are written.

!!! note "No links between two vaults"
    A link leads only to a note of the same vault. Two vaults in one collection are searched and narrowed together, but no arrow is drawn from a note of one to a note of the other, also when both have a note of that name.

## Tags

The `#tags` in the text of a note and the `tags` of its properties are tags of the document. The search has a column **Obsidian tags** for them, and `#garden/shade` is `shade` below `garden`: narrowing by `garden` finds it too. Large and small letters are one tag.

No tag is: a `#` in code or in a comment, the signs of a heading (`## Part`), the end of an address (`https://example.org/a#part`), `[[Note#Heading]]`, and a tag of digits only, as in Obsidian. A `#tag` among the words of a heading is one. Empty levels are left out: `#a//b` is `a/b`. A tag of the properties counts only if it could be written as a `#tag` in the text: letters, digits, `_`, `-` and `/`. Of one note the first 100 tags are kept, none longer than 100 characters.

A tag that you take out of a note goes at the next reading.

## Properties

The properties at the head of a note (its front matter, YAML between two lines of dashes) become what the search narrows by:

| Narrow by | Comes from |
|---|---|
| **Property** | `status`, `type`, `category` and `project`, and the keys you add in the settings. Each value is one choice, written with its key: *status: draft*. A list gives one for each of its values; yes and no are *true* and *false* |
| **Author** | `author` or `authors`, one name or a list |
| **Folder** | the folder of the note below the vault |

The drawer of a note also shows **Also called**, its `aliases`, and **Created**, its `created` date. A value is cut at 200 characters, and of a list the first 20 values are taken. `[[Name]]` in a value reads as *Name*.

Properties that cannot be read as YAML, are larger than 64 KB, or use YAML's references (`&name`, `*name`) or objects are not read at all: they stay in the text of the note, which then has neither properties nor tags of them.

## Settings of one vault

| Setting | Default | Meaning |
|---|---|---|
| New notes each time | 200 | how many new notes one reading takes |
| Folders of templates | `Templates` | folders whose notes are not read, with commas between them. HTMseek does not read Obsidian's own settings, so name the folder here if yours is called otherwise |
| Further properties | `none` | keys beside `status`, `type`, `category` and `project` for **Property**, with commas between them; at most 20. After a change every note is read again |
| Largest file, in MB | 100 | larger files are not read; a note never beyond 10 MB |

## Good to know

- A changed note **replaces** its old text and a deleted one is **forgotten**, as with a folder; change it under **Change**.
- A note that is moved or renamed is gone and new: one deleted, one added.
- When a note is renamed, every note that linked to it is read again, once, as its links lead elsewhere now.
- A folder that is renamed is forgotten at once, with all its notes, and returns at the pace of the readings: *New notes each time* at a time.
- A vault inside a vault, both attached, stores the notes of the inner one twice, once for each source.
- Two notes with exactly the same text, in one vault or in two, are shown once.
- When the Obsidian plugin is removed, the notes stay and can be searched; their tags are then no longer kept apart from the tags that the models make.
