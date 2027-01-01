# Settings

**Settings** in the rail holds what an administrator can change while HTMseek runs. It is for the whole installation, all collections together. Other accounts are told that the page is for administrators.

![The Settings page: the sections on the left, and the settings of the core, each with its value, what it does and its default](../images/settings.webp)

## The page

The sections are on the left. **Core** is HTMseek's own, with 27 settings. Below it, under **Sources**, are the sections of the plugins that bring settings. Of the six plugins, four do: `files`, `obsidian`, `pubmed` and `web`. The manual of each plugin describes its section. `htmseek-biomedical` and `htmseek-authors` have none.

Under the list of sections the page shows the version: *HTMseek 0.4.0, htm 0.4.0*. [Your data, backup and updates](operations.md#versions) says what the numbers mean.

Each setting shows:

- its name and what kind of value it takes;
- its value, in a field you can change;
- a sentence that says what it does;
- its **default**.

A setting marked **needs a restart** counts after HTMseek is stopped and started again. The others count the next time they are needed.

A value that you changed here is not overwritten by an update. No passwords or keys are settings: these stay in the environment.

## The settings you are most likely to change

| Setting | Default | What it does |
|---|---|---|
| `default_theme` | dark | the theme of somebody who has not chosen one |
| `results_shown` | 25 | documents on one page of the results |
| `column_values` | 6 | lines of each list beside the results before **More** |
| `graph_limit` | 60 | documents a graph draws until somebody chooses another number beside it |
| `graph_most` | 500 | the most documents somebody may choose to have drawn |
| `search_by_meaning` | on | whether a search by words also lists what is close in meaning. That asks a model |
| `meaning_from` | 70 | how close in meaning a document has to be, in percent |
| `offer_forget` | on | whether who is signed in is offered to forget a document |
| `whole_up_to` | 8000 | characters up to which a document is kept in one piece. Applies to what is stored from then on |
| `htm_threads` | 1 | how many jobs analyse documents at once. Needs a restart |
| `ask_model` | `qwen4-35b-a3b-mlx` | the model that answers questions and looks after the memory. Needs a restart |
| `visitor_questions` | 5 | questions that somebody who is not signed in may ask in an hour |
| `visitor_searches` | 20 | searches by meaning that such a visitor may make in 5 minutes |
| `allow_intranet` | off | whether sources may read addresses in the networks of this computer. No port is closed there, but the address of a web site has to begin with `https://` and cannot name a port |

The page lists the others, with what each does.

For this manual the settings were read and left as they are. Changing one was not tried.

## For one source only

Some settings can differ for one source. The form of a source lists them under **For this source only**. What one source has of its own wins over the page.

## The models

Three models do the work. They run in LM Studio on your computer. Their names are in the file `config/models.yml`.

| Model | Does | Size as loaded |
|---|---|---|
| `text-embedding-nomic-embed-text-v1.5` | the embedding of each text, for the search by meaning | 84 MB |
| `qwen4-35b-a3b-mlx` | reads the documents: tags, propositions, entities. Answers the questions in Ask and makes the caretakers' proposals | 32 GB |
| `openai/gpt-oss-20b` | named for the robots of HTM itself. It was never loaded while this manual was written | 12 GB |

!!! warning "The embedding model"
    The numbers of two embedding models cannot be compared. Decide on the embedding model before the first reading. Changing it later means that everything stored has to be embedded again, and this manual has no procedure for that.

Another model for tags, propositions or entities is used for the documents that come after the change. Those that are there stay as they are.

### More documents at a time

`htm_threads` is 1, so one step runs at a time, and the model stays free for a question between two steps. On a computer with room for more you can raise it. LM Studio then has to be set to answer as many requests at once, or they only wait there. This was not tried for this manual.

## Environment variables

A few things are said when HTMseek is started, before the command:

| Variable | Meaning | If not set | Tried for this manual |
|---|---|---|---|
| `PORT` | the port of the web server | 3000 | yes |
| `HTMSEEK_PLUGINS` | which plugins are loaded, see [Plugins](../managing/plugins.md#what-htmseek_plugins-says) | all that are installed | yes |
| `HTMSEEK_SERVICE_NAME` | the first part of the name of the memory's database, `<name>_development` | `htmseek` | yes |
| `HTMSEEK_DATABASE_URL` | PostgreSQL on another computer, or as another user | this computer | no |
| `HTM_PROVIDERS__LMS__URL` | where LM Studio is | `http://localhost:1234/v1` | no |
| `HTMSEEK_MODEL` | the model of the crew and the caretakers, unless `ask_model` was changed on the page | `qwen4-35b-a3b-mlx` | no |
