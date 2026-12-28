# Settings and models

## Environment variables

| Variable | Meaning | If not set |
|---|---|---|
| `HTMSEEK_DATABASE_URL` | PostgreSQL on another server, or another user. HTM insists on the database name `<service>_<environment>` | this computer |
| `HTMSEEK_SERVICE_NAME` | the memory's service name, and so the start of its database's name | `htmseek` |
| `HTM_PROVIDERS__LMS__URL` | where LM Studio is | `http://localhost:1234/v1` |
| `HTMSEEK_MODEL` | the model of the crew in *Ask* and of the caretakers | `qwen4-35b-a3b-mlx` |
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

One article at a time keeps the computer usable. If yours has room for more, raise `threads` of the queue `import` in `config/queue.yml`. This was not tried.
