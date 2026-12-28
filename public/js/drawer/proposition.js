import { day, h, thing } from '../ui.js';
import { select } from '../bus.js';
import { filter } from '../state.js';
import { entityThing, inGraph, onlyThese, list, marked, memoryPart, section, typesOf } from './parts.js';

export function proposition(it) {
  const step = (id, text) => h('button.btn.bare', { type: 'button', disabled: id == null, onclick: () => select('proposition', id) }, text);
  return {
    name: h('span.said', marked(it.text, typesOf(it.entities))),
    actions: [onlyThese([it.article.id]), inGraph(filter('like', '', it.article.id))],
    parts: [
      section('Where it is from', null, h('ul.things', h('li', thing('article', it.article.id, it.article.name), h('small', [it.article.venue, it.article.year].filter(Boolean).join(', ')))),
        h('div.steps', step(it.place.before, 'Previous'), h('span.quiet.num', `${it.place.at} of ${it.place.of} from this article`), step(it.place.after, 'Next'))),
      it.entities.length > 0 && section('Entities', it.entities.length, h('div.flow', it.entities.map(entityThing))),
      section('Similar propositions', null, list(it.similar, other => [
        h('button.sentence', { type: 'button', onclick: () => select('proposition', other.id) }, other.text),
        h('div.why', h('span.close', { title: 'How close the embeddings of the two sentences are, from 0 to 1' }, h('i', { style: { width: `${other.weight * 40}px` } }), `text ${other.weight.toFixed(2)}`),
          h('span', other.article.id === it.article.id ? 'same article' : [other.article.venue, other.article.year].filter(Boolean).join(', ')))
      ], { first: 5, className: 'sentences' })),
      memoryPart(it.memory, day)
    ]
  };
}
