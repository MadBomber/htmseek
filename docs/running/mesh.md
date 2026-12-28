# MeSH headings

PubMed's indexers give each article headings from a fixed vocabulary, MeSH. HTMseek can add them as tags. They are more reliable than the tags a model makes up, and they feed the right-hand spots in the Overview, the MeSH chart and the MeSH filter in Search.

## Import the vocabulary, once

You need `htm-cli` and the file [desc2026.gz](https://nlmpubs.nlm.nih.gov/projects/mesh/MESH_FILES/xmlmesh/desc2026.gz).

```bash
HTM_ENV=development HTM_SERVICE__NAME=htmseek \
HTM_DATABASE__URL=postgresql://localhost/htmseek_development \
  htm domains import mesh desc2026.gz --as vocabulary --name mesh
```

A database copied from one that has MeSH has it already.

## Then it goes by itself

In a collection whose domain is biomedical, HTMseek asks PubMed for the headings after each import, and once a day for articles that have none. PubMed adds them some weeks after an article appears, so new ones stay without for a while. The panel **Enrichers** on the Sources page tells the state: *3 of 5 documents, 2 waiting*.

Without the vocabulary everything else works. The headings are kept with the articles, but are no tags, and the panel says so. Once you have imported it, press **Ask again** there.
