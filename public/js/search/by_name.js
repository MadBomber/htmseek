// What is called by the words of the search: an author, a journal, a tag, a name in the texts. The words are looked for
// in the texts only, so for who typed the name of an author this is the way to the documents. It is asked for
// when the results are there, and they do not wait for it.
import { capital, count, h, plural } from '../ui.js';
import { tipped } from '../tips.js';

/** The line: what has the name, each with the number of documents that it leads to. choose(filter): takes it in the place of the words */
export const line = (called, words, choose) => called.length > 0 && h('div.by-name', h('p', `Found by the name “${words}”:`),
  h('div', called.map(one => tipped(h('button.btn', { type: 'button', 'data-filter': one.filter, onclick: () => choose(one.filter) }, h('span.of', `${capital(one.of)}:`), h('b', one.text), h('span.num', count(one.count))),
    `Show the ${plural(one.count, 'document')} with this name, whatever words are in the text`, { standing: true }))));

/** @returns { element, update({ query, answer }) } */
export function byName(state, { signal }) {
  const element = h('div.names-found', { 'aria-live': 'polite' });
  let asked = null; // the search that the line is of, or is on its way for
  const choose = filter => { const { query } = state.now(); state.go({ query: query.search('').byMeaning(false).with(filter) }); };
  return {
    element,
    async update({ query, answer }) {
      const key = query.onPage(1).sortedBy(null).byMeaning(false).toString();
      if (key !== asked) { asked = null; element.replaceChildren(); }
      if (!answer || asked === key || !query.words) return;
      asked = key;
      element.setAttribute('aria-busy', 'true');
      try {
        const { called } = await state.ask('/api/called', query, { signal });
        if (asked === key) element.replaceChildren(...[line(called, query.words, choose)].filter(Boolean));
      } catch (error) {
        if (asked === key) asked = null;
        if (error.name !== 'AbortError') console.error(error); // the results are right without it
      } finally {
        if (asked === key || asked === null) element.setAttribute('aria-busy', 'false');
      }
    }
  };
}
