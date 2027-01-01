import { count, h, thing } from '../ui.js';
import { facts, found, inGraph, list, narrowTo, section, upper, years } from './parts.js';
import { termAddress, termOf, vocabulary } from '../vocabularies.js';

// A tag below or beside this one, with the levels between them
const branch = tag => h('div.tag-row', h('span', tag.via.length > 0 && h('small.via', `${tag.via.map(upper).join(' › ')} › `), thing('tag', tag.id, upper(tag.name))), h('small.num', count(tag.articles)));

// Of very many tags the drawer is given the first only: total is there when it is more than these
const cut = (tags, total) => total > tags.length && h('p.quiet.small', `These are the ${count(tags.length)} with the most documents, of ${count(total)}.`);

export function tag(it) {
  const term = it.term, filed = it.vocabulary && vocabulary(it.vocabulary);
  const address = term && termAddress(filed, term.code);
  return {
    kindNote: filed ? termOf(filed) ?? 'from its source' : 'made by HTM',
    actions: [narrowTo(it.filter), inGraph(it.filter)],
    parts: [
      section(filed ? `Place in the ${filed.title} tree` : 'Place in the tag tree', 'articles here and below', h('ol.tree', it.path.map((level, i) => {
        const here = i === it.path.length - 1;
        return h('li', { style: { '--level': i }, 'aria-current': here && 'true' }, level.id != null && !here ? thing('tag', level.id, upper(level.label)) : h('span.level', upper(level.label)), h('small.num', count(level.articles)));
      }))),
      section('Below it', count(it.children_total ?? it.children.length), list(it.children, branch, { first: 8, className: 'tags' }), cut(it.children, it.children_total)),
      section('Beside it', count(it.siblings_total ?? it.siblings.length), list(it.siblings, branch, { first: 6, className: 'tags' }), cut(it.siblings, it.siblings_total)),
      term && section(`In ${filed.title}`, null, facts([
        [upper(filed.item), address ? h('a', { href: address, target: '_blank', rel: 'noopener' }, term.code) : term.code],
        ['Also called', term.synonyms.join('; ')]
      ]), term.elsewhere.length > 0 && h('p.quiet.small', term.elsewhere.length === 1 ? 'It is in one more place of the tree:' : `It is in ${term.elsewhere.length} more places of the tree:`),
      h('ul.elsewhere', term.elsewhere.map(path => h('li', path.map(upper).join(' › '))))),
      section('Articles over the years', null, years(it.years)),
      found(it)
    ]
  };
}
