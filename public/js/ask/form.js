// A new question, and what could be asked of these documents
import { manifest } from '../api.js';
import { count, h } from '../ui.js';
import { diagram, ROLES } from './diagram.js';
import { many, within } from './asked_of.js';

const DOCUMENTS = manifest.wording?.documents || 'documents';
// The domain's examples that are questions; the others are searches, for search/start.js
const EXAMPLES = (manifest.wording?.examples ?? []).filter(text => text.endsWith('?'));

/** What the crew will read. answer: of api/results, null while it is on its way */
export function reads(query, answer) {
  if (!answer) return '';
  const { total, listed, exact, sort } = answer;
  if (!total) return 'Nothing matches, so there is nothing to ask about. Take something away above.';
  return query.isEmpty ? `The crew reads the whole collection, ${count(total)} ${DOCUMENTS}.`
    : `The crew reads only ${many({ total, read: listed, exact, sort })} that match${total === 1 && exact !== false ? 'es' : ''} ${within(query.toString())}.`;
}

/** What is offered: made of what the documents name; the domain's own examples are about the whole collection */
export function offered(query, starters) {
  const own = query.isEmpty ? EXAMPLES.map(text => ({ text })) : [];
  return [...starters, ...own.filter(({ text }) => !starters.some(one => one.text === text))];
}

/** @param ask(question)  @returns { el, side, given(query, answer), offer(starters), asking(question), say(...nodes), focus(), text } */
export function form({ text = '', ask }) {
  const input = h('textarea', { id: 'question', rows: 2, maxLength: manifest.longest_question, placeholder: 'What do you want to know?', value: text, 'aria-label': 'Your question', 'aria-describedby': 'question-reads' });
  const button = h('button.btn.primary', 'Ask the crew'), scope = h('p.reads', { id: 'question-reads' }), said = h('div', { role: 'alert' }), starters = h('section.starters', { hidden: true });
  let sent = false;
  const made = h('form.question', { onsubmit: event => { event.preventDefault(); if (button.disabled) return; if (input.value.trim()) ask(input.value.trim()); else input.focus(); } },
    input, h('div', h('p', 'Enter asks. Shift and Enter begins a new line.'), button));
  input.addEventListener('keydown', event => { if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) { event.preventDefault(); made.requestSubmit(); } });
  return {
    el: h('div.findings.new', said, made, scope, starters),
    side: h('aside.crew', diagram().el, h('p.crew-is', 'Six robots share the work. They know only what these documents say, cite it, and check each statement against its source.'),
      h('dl.roles', Object.values(ROLES).map(([name, does]) => [h('dt', name), h('dd', does)]))),
    given(query, answer) {
      scope.textContent = reads(query, answer);
      button.disabled = sent || answer?.total === 0;
      if (answer?.total === 0) starters.hidden = true;
    },
    offer(all) {
      starters.hidden = !all.length || button.disabled;
      starters.replaceChildren(h('h2', 'Questions to start from'),
        h('ul', all.map(one => h('li', h('button', { type: 'button', onclick: () => ask(one.text) }, h('span', one.text), one.articles && h('small', `${count(one.articles)} of them name${one.articles === 1 ? 's' : ''} it`))))));
    },
    get text() { return input.value; },
    asking(question) { input.value = question; sent = button.disabled = true; button.textContent = 'Asking…'; },
    say(...nodes) { said.replaceChildren(...nodes); },
    focus() { if (matchMedia('(hover: hover)').matches && document.activeElement === document.body) input.focus({ preventScroll: true }); }
  };
}
