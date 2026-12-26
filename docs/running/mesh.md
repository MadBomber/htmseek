# MeSH headings

PubMed's indexers give each article headings from a fixed vocabulary, MeSH. The atlas can add them as tags. They are more reliable than the tags a model makes up, and they feed the right-hand spots in the Overview, the MeSH chart and the MeSH filter in Search.

## Import the vocabulary, once

You need `htm-cli` and the file [desc2026.gz](https://nlmpubs.nlm.nih.gov/projects/mesh/MESH_FILES/xmlmesh/desc2026.gz).

```bash
HTM_ENV=development HTM_SERVICE__NAME=pubmed_atlas \
HTM_DATABASE__URL=postgresql://localhost/pubmed_atlas_development \
  htm domains import mesh desc2026.gz --as vocabulary --name mesh
```

A database copied from one that has MeSH has it already.

## Then it goes by itself

After each import, and every night, the atlas asks PubMed for the headings of articles that have none. PubMed adds them some weeks after an article appears, so new ones stay without for a while. The box on the Feeds page tells the state: *2 of 5 articles without headings got them.*

Without the vocabulary everything else works, and the Feeds page says that MeSH is missing.
