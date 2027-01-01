# A first tour

This tour makes a collection, fills it and searches it. It takes about half an hour, most of it waiting for the models. HTMseek has to be [installed and started](running/installation.md), and you have to be signed in.

You need a folder with some text files in it. Ten to twenty short Markdown or text files are enough. Everything in the folder goes to the models, so take one whose files may be read.

## 1. Make a collection

A new installation opens on **Collections**, with a form.

![The Collections page of a new installation, with the form for a new collection filled in](images/collection-new.webp)

1. Give the collection a name.
2. Leave **Read its documents as** on *General*.
3. Leave it *Private*.
4. Press **Create, then attach sources**.

## 2. Attach a source

HTMseek now shows the Sources page of the new collection. It says *No sources yet*. Press **Attach a source**. The form **Add a source** opens; the buttons at its top are the kinds of source that are installed.

![The form for a new source of the kind Folder: a name, the path of the folder, how often to read it](images/source-new.webp)

1. Choose **Folder**.
2. Give the source a name.
3. Under **Folder**, type the full path of your folder, such as `/Users/Shared/garden-notes`.
4. Press **Add and read it**.

The kind *Folder* comes from the plugin `htmseek-files`. Its [manual](https://github.com/MadBomber/htmseek-files/blob/main/docs/manual.md) says which files are read and what the other fields mean.

## 3. Watch the reading

HTMseek reads the folder at once. The page of the source says what it found: *16 documents: 16 new, 0 already here*.

Open **Sources** in the rail. The table **Steps** shows how far the documents are.

![The Sources page during a first reading: sixteen documents are stored, three have their tags, propositions and entities](images/sources.webp)

*Stored* and *Embedding* are done within seconds. *Tags*, *Propositions* and *Entities* are the work of the large model. For the twenty short notes of this manual they took nine and a half minutes. The page refreshes by itself.

You need not wait. A document is found by its words as soon as it is stored.

## 4. Search, and narrow

Open **Start** in the rail. Type a word into the field and press **Search**.

![A search for compost, narrowed by the tag compost: four documents, with the column of counts on the left](images/search.webp)

The column on the left counts what the documents found have in common. The number beside a line is how many documents are left when you click it. Click one. It appears above the results with an ×, which takes it away again.

## 5. Open a document

Click a title. The document opens in a drawer on the right, with its text, the statements a model took from it, the names in it and its tags.

![A document open in the drawer beside the results, with its text and its propositions](images/drawer.webp)

Click an underlined name. The drawer now shows that name and the documents that have it. ++esc++ closes the drawer.

## 6. Look at them in other ways

The tabs above the results show the same documents differently.

- **Distributions** shows how they spread over the years, the folders, the tags and the names.
- **Graph** draws them with what they share.
- **Ask** answers a question from them.

## 7. Ask a question

Open the tab **Ask**, type a question about your documents and press ++enter++. Six robots work on it, and you can read along. The question in the picture took 75 seconds.

![An answer of the crew, with numbered sources beside it and the remark "corrected" on two statements](images/ask.webp)

The numbers lead to the sentences the answer rests on.

## What next

- [What is in HTMseek](concepts.md) explains the words used here.
- [Sources and readings](managing/sources.md) says what happens when your files change.
- [What takes long](running/time.md) says what to expect from a large source.
