# JavaScript libraries

HTMseek's own scripts are plain modules in `public/js`; nothing builds them. The libraries of others are few, and all of them are in one place:

| Library | What it is for | Fetched |
|---|---|---|
| Vega, Vega-Lite and Vega-Embed | Every chart | When the first chart of a page is drawn |
| vega-interpreter | Reads Vega's expressions, because the page's content security policy forbids `eval` | With them |
| 3d-force-graph, with three.js | The Graph tab of a search | When the Graph tab is opened |
| float-tooltip | Tooltips; it is the copy that the graph brings | With the graph, or when a script imports it |

To run, test or deploy HTMseek you need none of what follows. You need it to change a library.

## Where they are

| Path | What it is |
|---|---|
| `vendor/npm/package.json` | The libraries, each in one exact version |
| `vendor/npm/package-lock.json` | Everything they need, each with its version and a hash |
| `vendor/npm/entries/` | One file for each module a page may import. Its name is the name in `config/importmap.rb`; what it exports is what the pages get. The entries of one folder are built together and share what they have in common; the folders share nothing |
| `vendor/npm/build.rb` | Builds them, with npm and esbuild |
| `vendor/npm/built.json` | The sha256 of each built file, and of what it was built from |
| `vendor/javascript/` | The built files, and `LICENSES.txt` with the version and licence of every package in them. Never change one by hand |

`chunk-….digested.js` in `vendor/javascript` is what two modules share. They import it by themselves; it has no name in the import map, and its file name changes with its contents.

## Update a library

You need [Node.js](https://nodejs.org) 20 or later, with npm, and the network.

1. Set the version. In `vendor/npm`:

    ```bash
    npm install --package-lock-only --save-exact vega-lite@6.4.3
    ```

    This changes `package.json` and `package-lock.json` and installs nothing. Always give an exact version.

2. Build:

    ```bash
    ruby vendor/npm/build.rb        # or: bin/rails htmseek:javascript:build
    ```

    It installs what the lock file says into `vendor/npm/node_modules` (which git ignores), builds, takes away the files of the last build and writes the new ones, the licences and `built.json`. It prints the size of each file. Building again from the same lock file gives the same bytes.

3. If the library has a line in `config/importmap.rb`, change the version in its comment there.

4. Run the tests that know these files, and the browser's (they need Chrome):

    ```bash
    bin/rails test test/htmseek/javascript_libraries_test.rb test/htmseek/charts_scripts_test.rb test/browser
    ```

5. Look at it in the browser, see below.

6. Commit all of `vendor/npm` and `vendor/javascript` (`git add -A vendor/npm vendor/javascript`: a chunk may have a new name, and the old file is gone), and `config/importmap.rb` if you changed it.

`javascript_libraries_test.rb` fails when a built file does not have the sha256 that `built.json` says, when a file is in `vendor/javascript` that the build did not make, and when `package.json`, the lock file or an entry changed since the last build. So a pull request that only changes the lock file, as Dependabot's do, fails until somebody builds.

## Check in the browser

With the browser's console open, in a collection that has documents:

- **A search, tab Distributions:** every chart is drawn. Point at a mark: its tooltip shows. Click a mark: the search narrows. In a chart's menu, save it as SVG and as PNG.
- **Memory** and **Ask** (an answer with a chart): their charts are drawn.
- **A search, tab Graph:** the picture is drawn and comes to rest. Turn it, zoom, point at a point (its name shows), click a shared point (the search narrows) and a document (the drawer opens).
- **Another theme**, chosen at the bottom of the rail: charts and picture take its colours without a reload.
- **The console is empty.** A line about `Content-Security-Policy` or `unsafe-eval` means that a library tried to make a function from text: the charts must go on using the interpreter (`ast: true` and `expr` in `public/js/charts.js`), and the policy is not to be loosened.
- **The network panel** shows requests to this server only, and none for `vega-…` before a chart is drawn or for `3d-force-graph` before the Graph tab is opened.

## Add a library

Add it with `npm install --package-lock-only --save-exact name@version`, write an entry for it in a folder of `vendor/npm/entries/` (in the folder of a library it shares much with, or in a new one), build, and pin the entry's name in `config/importmap.rb` with `preload: false`. A script of a page then imports it by that name, best with `import('name')` where it is first needed.

## Known advisories

```bash
bin/rails htmseek:javascript:audit
```

asks npm whether a package in the lock file has a known advisory, and fails when one has. It needs npm and the network, and installs nothing. Dependabot reads the same lock file (`.github/dependabot.yml`).
