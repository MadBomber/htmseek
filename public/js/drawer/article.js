import { day, h, mark, plural, thing, typeName, ENTITY_TYPES } from '../ui.js';
import { tipped } from '../tips.js';
import { select } from '../bus.js';
import { add, viewsOf } from '../components/extensions.js';
import { termsOf, vocabulary } from '../vocabularies.js';
import { manifest } from '../api.js';
import { filter } from '../state.js';
import { facetsOf, filterOf } from './facets.js';
import { said } from './people.js';
import { versions } from './versions.js';
import { written } from './markdown.js';
import { documentsInGraph, entityThing, facts, narrowTo, onlyThese, list, marked, memoryPart, name, paragraphs, section, typeColor, typesOf, upper } from './parts.js';

const out = (href, text) => h('a', { href, target: '_blank', rel: 'noopener' }, text);

const people = names => { const who = said(names, viewsOf('drawer')); return who && h('p.people', who); };

/** What plugins add about an article, each in a place of its own: [{ place, leave }] */
const added = it => viewsOf('drawer').map(view => { const place = h('div.added'); return { place, leave: add(view, place, it).leave }; });

const isWeb = address => /^https?:\/\//.test(address ?? '');
const links = (it, given) => given.flatMap(facet => facet.values.map(value => tipped(h('a', { href: value.address, target: '_blank', rel: 'noopener' }, facet.values.length > 1 ? `${facet.label} ${value.text}` : facet.label), value.text)))
  .concat(isWeb(it.url) && !given.some(facet => facet.values.some(value => value.address === it.url)) ? [out(it.url, 'Open at the source')] : []);
/** The tags of each vocabulary: [[vocabulary, tags]] */
const filed = tags => Object.entries(Object.groupBy(tags.filter(tag => tag.vocabulary), tag => tag.vocabulary)).map(([name, own]) => [vocabulary(name), own]);

/** The values of a facet, each a way to narrow by it */
const valued = ({ key, label, values }) => [label, h('span.values', values.map(({ text }) => h('span', text, ' ', narrowTo(filterOf(key, text, manifest.facets ?? []), 'narrow', 'a.narrow'))))];

const byType = entities => Object.keys(ENTITY_TYPES).concat('other').map(type =>
  [type, entities.filter(entity => (ENTITY_TYPES[entity.type] ? entity.type : 'other') === type)]).filter(([, found]) => found.length);

/** The documents at the other end of its links: each opens here. The kind of a link is what its source wrote */
const linkRow = other => [thing('article', other.id, other.title), other.kind && h('small.kind', other.kind)];
const linkedPart = (title, others, total) => section(title, total, list(others, linkRow, { first: 8, className: 'things' }),
  total > others.length && h('p.quiet.small', `The first ${others.length} are listed.`));

const tagRow = tag => h('div.tag-row', thing('tag', tag.id, tag.name), h('small.num', tag.articles),
  h('span.path', tag.path.map(upper).join(' › ')));

export function article(it) {
  const more = added(it);
  const types = typesOf(it.entities);
  const free = it.tags.filter(tag => !tag.vocabulary), facets = facetsOf(it);
  return {
    leave: () => more.forEach(one => one.leave()),
    before: [
      people(it.people),
      h('p.quiet', [it.venue, day(it.date)].filter(Boolean).join(', ')),
      h('p.links', links(it, facets.links)),
      facets.said.length > 0 && facts(facets.said.map(valued)),
      more.map(one => one.place)
    ],
    actions: [narrowTo(filter('like', '', it.id), 'More like this one'), it.similar.length > 0 && onlyThese([it.id, ...it.similar.map(other => other.id)], 'Only it and similar ones'), documentsInGraph([it.id])],
    parts: [
      section('Text', it.pieces > 1 ? `in ${it.pieces} parts` : null, h('div.document-text', it.format === 'markdown' ? written(it.text, types) : paragraphs(it.text, types))),
      section('Propositions', it.propositions.length, list(it.propositions, one =>
        h('button.sentence', { type: 'button', onclick: () => select('proposition', one.id) }, marked(one.text, types, false)), { first: 5, className: 'sentences' })),
      section('Entities', it.entities.length, byType(it.entities).map(([type, found]) =>
        h('div.by-type', h('h4', mark('entity', typeColor(type)), upper(typeName(type))), h('div.flow', found.map(entityThing))))),
      filed(it.tags).map(([one, tags]) => section(termsOf(one), tags.length, list(tags, tagRow, { first: 8, className: 'tags' }))),
      section('Other tags', free.length, list(free, tagRow, { first: 5, className: 'tags' })),
      linkedPart('Links to', it.links_to ?? [], it.link_counts?.links_to ?? 0),
      linkedPart('Linked from', it.linked_from ?? [], it.link_counts?.linked_from ?? 0),
      section('Similar articles', null, list(it.similar, other => [
        thing('article', other.id, other.name),
        h('div.why', other.text != null && tipped(h('span.close', h('i', { style: { width: `${other.text * 40}px` } }), `text ${other.text.toFixed(2)}`), 'How close the embeddings of the two texts are, from 0 to 1'),
          other.shared.length > 0 && h('span', 'both name ', other.shared.map((entity, i) => [i > 0 && ', ', name(entity.id, entity.name, entity.type)])))
      ], { first: 6, className: 'similar' })),
      memoryPart(it.memory, day),
      versions(it)
    ]
  };
}
