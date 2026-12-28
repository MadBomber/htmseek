# Settings and models

## The Settings page

An administrator changes these under **Settings**, while HTMseek runs. Each plugin brings a section of its own. A key shows its default, and who changed it and when; **reset** goes back. Saving writes only the fields you changed. A key marked *not in use yet* has no effect.

The first of these that has a value wins:

1. what one source has of its own, for the keys that allow it
2. what was saved on the page
3. the environment variable, for the keys that name one
4. the default of the plugin

A change is read the next time it is needed. A key marked *needs a restart* counts after HTMseek and its jobs are started again. No passwords or keys are settings; they stay in the environment.

### For one source (for plugin and page writers)

A form of a source renders the fields with `render "settings/overrides", source: source` and permits `own_settings: {}`; `Source#own_settings=` takes them. An empty field means "as the settings say".

## Environment variables

| Variable | Meaning | If not set |
|---|---|---|
| `HTMSEEK_DATABASE_URL` | PostgreSQL on another server, or another user. HTM insists on the database name `<service>_<environment>` | this computer |
| `HTMSEEK_SERVICE_NAME` | the memory's service name, and so the start of its database's name | `htmseek` |
| `HTM_PROVIDERS__LMS__URL` | where LM Studio is | `http://localhost:1234/v1` |
| `HTMSEEK_MODEL` | the model of the crew in *Ask* and of the caretakers, unless one was saved on the Settings page | `qwen4-35b-a3b-mlx` |
| `HTMSEEK_PARALLEL` | how many robots may ask the model at once, 1 to 4 | 1 |
| `HTMSEEK_STORAGE` | where answers and the run log are kept | `storage/htmseek` |
| `PORT` | the web server's port | 3000 |
| `SOLID_QUEUE_IN_PUMA` | runs the jobs inside the web server | separate |

## The models that read the articles

They are in `config/models.yml`, one for each job:

| Entry | Does |
|---|---|
| `embedding` | turns a text into numbers, for searching by meaning |
| `tag` | suggests tags; also reads the question in *Both together* |
| `proposition` | takes the facts from an abstract |
| `entity` | finds the named things |
| `robots` | HTM's own robots |

Restart after a change.

!!! warning "The embedding model"
    Vectors of two models can't be compared. If you change `embedding`, all that is stored must be embedded again. Best decide before the first import.

Another `tag`, `proposition` or `entity` model is used for new articles only; the ones that are there stay as they are.

## More articles at a time

One step at a time keeps the models free for questions. If your computer has room for more, raise **Htm threads** in the settings, up to 8, and restart. LM Studio has to be set to answer as many requests at once, or they only wait there.
