# Knowledge

Only the named things and how they are tied: which drug treats what, which gene is a marker for which disease.

![The knowledge graph](../images/knowledge.webp)

An **arrow** is a relation read from a sentence, such as *treats* or *causes*. A **thin line** only says that two things are named together.

!!! note "Read by rules, not understood"
    Relations are found from the wording of sentences, with the rules of the collection's domain. A domain without rules, such as *General*, has thin lines only. When the rules for medical texts were written, 103 relations were checked by hand and 89 were right; most of the others had the direction reversed. *Cytarabine treats leukemia* may also mean that a trial tried it. Click a line and read its sentences.

## The four tabs

### Graph

Click a name to put it in the centre and see what it is tied to. Click a line with an arrow for the sentences behind it.

The coloured buttons switch types of things on and off. Choose one kind of relation in the list. **Articles, at least** leaves out what few articles say. Pairs tied to nothing else are hidden until you press **Show … separate pairs**.

### Relations

The same as a list, by kind of relation, with those that most articles state first. Good for *"which drugs are said to treat something here?"*

### Leads

![Leads: two things that no article names together](../images/leads.webp)

Two things that **no article names together**, though each is named with the same third one. If A is tied to B in one article, and B to C in another, then A and C may be worth connecting. This is Swanson's ABC model of finding hidden links in the literature.

The numbers count the articles that name both; press one to light them up. A lead is an idea to look into, never a finding. Your searches may also simply have missed the article that names both: check PubMed first.

### Matrix

Choose a type for the rows and one for the columns, such as chemicals and diseases. Each cell counts the articles that name both. A gold border means that a relation was read as well. Click a cell for its articles. Empty cells can be telling too.
