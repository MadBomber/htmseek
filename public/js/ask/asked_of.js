// What a question was, or will be, asked of, in words
import { manifest } from '../api.js';
import { filter, read } from '../query.js';
import { steps } from '../search/trail.js';
import { count, h } from '../ui.js';

const DOCUMENTS = manifest.wording?.documents || 'documents';
const MOST = 100; // that a filter can name

/** What a query narrows by: "“shade”, Room: hall". Empty for all documents */
export const within = query => steps(read(query ?? '')).map(step => step.text).join(', ');

const FIRST = { newest: 'newest', oldest: 'oldest', best: 'best matches' };

/** "the 57 garden notes", or which part of them. exact: false when there are more than total; sort: by what the first were taken */
export function many({ total, read: seen, exact = true, sort }) {
  if (total == null) return `the ${DOCUMENTS}`;
  if (total === 1 && exact) return `the only one of the ${DOCUMENTS}`;
  const all = exact ? `the ${count(total)}` : `at least ${count(total)}`;
  return seen != null && (seen < total || !exact) ? `the ${count(seen)} ${FIRST[sort] ?? 'first'} of ${all} ${DOCUMENTS}` : `${all} ${DOCUMENTS}`;
}

/** @param page of a run, or what its start said: query, total, exact, read, sort. A page from before there was a query has none
 *  @returns nodes, with a link to the documents */
export function askedOf(page, state) {
  const said = within(page.query);
  if (!said) return [`Asked of the whole collection${page.total == null ? '' : `, ${count(page.total)} ${DOCUMENTS}`}.`];
  return ['Asked of ', h('a', { href: state.href({ tab: 'results', query: read(page.query), run: null }) }, `${many(page)} that match${page.total === 1 && page.exact !== false ? 'es' : ''}`), ` ${said}.`];
}

/** The search a page was asked with, narrowed to some of its documents; null when they are too many to be named */
export function only(page, ids) {
  const query = read(page?.query ?? ''), some = [...new Set(ids)].sort((a, b) => a - b);
  return some.length && some.length <= MOST && !query.isFull ? query.with(filter('only', '', some.join('-'))) : null;
}
