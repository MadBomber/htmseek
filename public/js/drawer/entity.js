import { count, h, mark, plural, typeName } from '../ui.js';
import { tipped } from '../tips.js';
import { select } from '../bus.js';
import { entityThing, found, go, inGraph, list, narrowTo, section, typeColor, upper, years } from './parts.js';

export function entity(it) {
  const together = it.goes_with.reduce((sum, group) => sum + group.sentences, 0), most = Math.max(1, ...it.related.map(other => other.weight));
  return {
    kindNote: typeName(it.type), color: typeColor(it.type),
    before: [it.aliases.length > 0 && h('p.quiet', 'Also written ', it.aliases.join(', '))],
    actions: [narrowTo(it.filter), inGraph(it.filter),
      go(`#/ask?q=${encodeURIComponent(`What is known about ${it.name}?`)}`, 'Ask about it')],
    parts: [
      section('Articles over the years', null, years(it.years)),
      together > 0 && section('What it is named with', it.sentences > it.sentences_read ? `in the first ${count(it.sentences_read)} sentences` : 'in the same sentence',
        h('div.share', { role: 'img', 'aria-label': it.goes_with.map(group => `${typeName(group.type)} ${group.sentences}`).join(', ') },
          it.goes_with.map(group => tipped(h('i', { style: { 'flex-grow': group.sentences, background: typeColor(group.type) } }), `${upper(typeName(group.type))}: ${group.sentences}`, { reach: false }))),
        h('dl.with', it.goes_with.map(group => h('div', h('dt', mark('entity', typeColor(group.type)), upper(typeName(group.type)), h('small.num', count(group.entities))), h('dd', h('p.quiet.small', `together in ${plural(group.sentences, 'sentence')}`), h('div.flow', group.top.map(entityThing))))))),
      section('Related entities', 'memories that name both', list(it.related, other =>
        h('div.bar-row', entityThing(other), h('span.track', h('i', { style: { width: `${other.weight / most * 100}%`, background: typeColor(other.type) } })), h('small.num', count(other.weight))), { first: 8, className: 'bars' })),
      section('Propositions that name it', count(it.sentences), list(it.propositions, one =>
        h('button.sentence', { type: 'button', onclick: () => select('proposition', one.id) }, one.text), { first: 5, className: 'sentences' }), it.sentences > it.propositions.length && h('p.quiet.small', `The first ${count(it.propositions.length)} are listed.`)),
      found(it)
    ]
  };
}
