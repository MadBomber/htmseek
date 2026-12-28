import { day, h, mark, plural, thing, typeName, ENTITY_TYPES } from '../ui.js';
import { select } from '../bus.js';
import { add, viewsOf } from '../components/extensions.js';
import { termsOf, vocabulary } from '../vocabularies.js';
import { versions } from './versions.js';
import { entityThing, facts, go, lightUp, list, marked, memoryPart, name, paragraphs, section, typeColor, typesOf, upper } from './parts.js';

const out = (href, text) => h('a', { href, target: '_blank', rel: 'noopener' }, text);

// The authors extension says who wrote it, with links; without it the names are said here
const people = names => names.length > 0 && !viewsOf('drawer').some(view => view.id === 'authors.names') && h('p.people', names.join(', '));

/** The facets that are not said elsewhere: where it appeared and the people are above.
 *  @returns { links: those with an address, said: [label, words] of the others } */
export function facetsOf({ facets, venue, people: names }) {
  const words = facet => facet.values.map(value => value.text), above = [[venue], names].map(list => list.join('\n'));
  const own = facets.filter(facet => !above.includes(words(facet).join('\n')));
  const linked = facet => facet.values.some(value => value.address);
  return { links: own.filter(linked), said: own.filter(facet => !linked(facet)).map(facet => [facet.label, words(facet).join(', ')]) };
}

/** What plugins add about an article, each in a place of its own */
const added = it => viewsOf('drawer').map(view => { const place = h('div.added'); add(view, place, it); return place; });

const isWeb = address => /^https?:\/\//.test(address ?? '');
const links = (it, given) => given.flatMap(facet => facet.values.map(value => h('a', { href: value.address, target: '_blank', rel: 'noopener', title: value.text }, facet.values.length > 1 ? `${facet.label} ${value.text}` : facet.label)))
  .concat(isWeb(it.url) && !given.some(facet => facet.values.some(value => value.address === it.url)) ? [out(it.url, 'Open at the source')] : []);
/** The tags of each vocabulary: [[vocabulary, tags]] */
const filed = tags => Object.entries(Object.groupBy(tags.filter(tag => tag.vocabulary), tag => tag.vocabulary)).map(([name, own]) => [vocabulary(name), own]);

const byType = entities => Object.keys(ENTITY_TYPES).concat('other').map(type =>
  [type, entities.filter(entity => (ENTITY_TYPES[entity.type] ? entity.type : 'other') === type)]).filter(([, found]) => found.length);

const tagRow = tag => h('div.tag-row', thing('tag', tag.id, tag.name), h('small.num', tag.articles),
  h('span.path', tag.path.map(upper).join(' › ')));

export function article(it) {
  const types = typesOf(it.entities);
  const free = it.tags.filter(tag => !tag.vocabulary), facets = facetsOf(it);
  return {
    before: [
      people(it.people),
      h('p.quiet', [it.venue, day(it.date)].filter(Boolean).join(', ')),
      h('p.links', links(it, facets.links)),
      facets.said.length > 0 && facts(facets.said),
      added(it)
    ],
    actions: [lightUp([it.id], it.name), it.similar.length > 0 && lightUp([it.id, ...it.similar.map(other => other.id)], `like “${it.name}”`, 'With similar ones'), go(`#/graph?article=${it.id}`, 'Show in graph')],
    parts: [
      section('Text', it.pieces > 1 ? `in ${it.pieces} parts` : null, h('div.abstract', paragraphs(it.abstract, types))),
      it.topic && section('Topic', plural(it.topic.size, 'article'), thing('topic', it.topic.id, upper(it.topic.name))),
      section('Propositions', it.propositions.length, list(it.propositions, one =>
        h('button.sentence', { type: 'button', onclick: () => select('proposition', one.id) }, marked(one.text, types, false)), { first: 5, className: 'sentences' })),
      section('Entities', it.entities.length, byType(it.entities).map(([type, found]) =>
        h('div.by-type', h('h4', mark('entity', typeColor(type)), upper(typeName(type))), h('div.flow', found.map(entityThing))))),
      filed(it.tags).map(([one, tags]) => section(termsOf(one), tags.length, list(tags, tagRow, { first: 8, className: 'tags' }))),
      section('Other tags', free.length, list(free, tagRow, { first: 5, className: 'tags' })),
      section('Similar articles', null, list(it.similar, other => [
        thing('article', other.id, other.name),
        h('div.why', other.text != null && h('span.close', { title: 'How close the embeddings of the two texts are, from 0 to 1' }, h('i', { style: { width: `${other.text * 40}px` } }), `text ${other.text.toFixed(2)}`),
          other.shared.length > 0 && h('span', 'both name ', other.shared.map((entity, i) => [i > 0 && ', ', name(entity.id, entity.name, entity.type)])))
      ], { first: 6, className: 'similar' })),
      memoryPart(it.memory, day),
      versions(it)
    ]
  };
}
