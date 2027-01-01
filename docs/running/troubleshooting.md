# When something goes wrong

Each entry says whether it was seen while this manual was written. The others are what HTMseek is built to say; they were not provoked.

## When installing and starting

**`bin/rails db:prepare` prints many lines with `database "htmseek_development" does not exist`** (seen)
:   On a new installation this is expected. The command still does its work. Run `bin/rails htmseek:database` next; it makes that database.

**HTMseek does not start, and names a plugin** (seen)
:   `HTMSEEK_PLUGINS` leaves out a plugin that another one needs, or has a word that fits nothing. The message names the word. See [Plugins](../managing/plugins.md#what-htmseek_plugins-says).

**HTMseek does not start after an update, and names a gem** (not provoked)
:   Run `bundle install`.

**HTMseek does not start, and says that a plugin is older or newer than this HTMseek** (seen)
:   A plugin has the first two numbers of the HTMseek it is for. For an older plugin, run the `bundle update htmseek-<name>` that the message names. For a newer one, update HTMseek, or go back to the plugins that came with it: `git checkout Gemfile.lock`, then `bundle install`. See [When a plugin does not fit](operations.md#when-a-plugin-does-not-fit).

**Port 3000 is taken** (not provoked)
:   Start with another one: `PORT=3001 bin/dev`.

**A database name "does not match expected"** (not provoked)
:   The memory's database must be named `<service>_development`. The service is `htmseek` unless `HTMSEEK_SERVICE_NAME` names another.

**After an update a page behaves oddly** (not provoked)
:   Reload the page. A page that was open during the update can still run the scripts of the old version ([issue #62](https://github.com/MadBomber/htmseek/issues/62)).

## On the Sources page

**Documents wait, and nothing happens** (not provoked)
:   Look at three things, in this order:

    1. Is the source paused? Press **Go on**.
    2. Does the Jobs page say that the work of the models is held? An administrator presses **Let it go on** there.
    3. Does LM Studio answer? Run `lms server status` in a terminal. If the server is not running, `lms server start` starts it. HTMseek tries again by itself after some minutes.

**The Sources page says that nothing runs the jobs** (not provoked)
:   The jobs are not running. Stop HTMseek and start it with `bin/dev`, which starts the web server and the jobs together.

**A document is listed as failed** (not provoked)
:   The page of the source lists it with the step and the reason, and the [Jobs page](jobs.md#do-something-again) has the button to run it again. A reason that stays, such as a text a model cannot cope with, makes it fail again.

**A source could not be read** (not provoked)
:   The page of the source gives the reason of the last try. **Read now** tries at once. For what a kind of source needs, see the manual of its [plugin](../managing/plugins.md).

**I said they are gone, and they are still there** (not provoked)
:   The page of the source says how many are still to be taken for gone. A job does that in batches, which can take several minutes. If the job was lost, HTMseek starts another within a minute. If it failed, HTMseek waits a minute before the next try and twice as long after each further failure, up to a day. The [Jobs page](jobs.md#do-something-again) has the reason and the button to run it again at once. Where the source's setting says *keep*, the documents stay in the collection and are only marked as gone.

**A plugin's sources are "not read"** (seen)
:   The plugin is installed and was left out with `HTMSEEK_PLUGINS`. The Plugins page says so. Start HTMseek without that word.

**It takes very long** (seen)
:   That is how it is with a model on your own computer. See [What takes long](time.md).

## In the search

**Nothing matches all of that** (seen)
:   No document has all of your words. Use fewer words, or take a step away above the results. What is close in meaning is listed below.

**A document I expect is missing** (not provoked)
:   Perhaps it is above the source's limit of new documents for one reading, and comes with the next. Or it was [forgotten](../using/drawer.md#forgetting-a-document): look in the list of forgotten documents.

**A name that I know is in the text is not in the lists** (seen)
:   The models find names of five kinds in the General domain, and miss some. The text is still found by its words.

**The same author is listed twice in the graph** (seen)
:   Once as what the source says and once as what the plugin `htmseek-authors` made of it.

**A tooltip is under my pointer** (not seen)
:   Say how tall your pointer is, on [Preferences](../using/preferences.md).

## In Ask

**The crew is busy** (not provoked)
:   The crew takes one question at a time. Try again in a minute or two.

**An answer says that the documents have nothing on it** (not provoked)
:   The crew answers from your documents only. Try other words, or look with [Search](../using/search.md) whether a document says it at all.

**A statement is right but leaves something out** (known, [issue #65](https://github.com/MadBomber/htmseek/issues/65))
:   Read the source of the statement. It is one click on its number.

## On the Memory page

**Very many cases of the contradiction detector** (seen)
:   Most are none. You need not work through them.

**A change cannot be undone** (seen)
:   The page says so before you apply it, and after. A merge of two tags is one of these. Only a [backup](operations.md#backup) made before brings the old state back.

## When you report a fault

Faults are reported at <https://github.com/MadBomber/htmseek/issues>. Say which page it was, what you did step by step, and what you saw. More is in the file `log/development.log` in the folder `htmseek`; it can contain the text of your documents and your questions, so read it before you share it.

[Not built, or known to be broken](known.md) lists what is known already.
