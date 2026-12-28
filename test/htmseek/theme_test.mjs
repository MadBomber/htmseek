// The colours of the theme in the browser, and how it is changed. Run by
// theme_test.rb, or alone: node --test test/htmseek/theme_test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const values = { '--c1': ' #338ced ', '--ink': '#e9eef6' };
let reads = 0;
globalThis.document = { documentElement: {} };
globalThis.getComputedStyle = () => ({ getPropertyValue: name => { reads++; return values[name] ?? ''; } });
const heard = new EventTarget();
globalThis.addEventListener = heard.addEventListener.bind(heard);
const { token, faded, forget, THEME_CHANGE } = await import('../../public/js/tokens.js');

test('a token is read from the root element once', () => {
  forget();
  reads = 0;
  assert.deepEqual([token('c1'), token('c1')], ['#338ced', '#338ced']);
  assert.equal(reads, 1);
  assert.equal(faded('ink', 0.5), '#e9eef680');
  assert.equal(token('nothing'), '');
});

test('it is read again after the theme changed', () => {
  forget();
  assert.equal(token('c1'), '#338ced');
  values['--c1'] = '#1b6cc8';
  assert.equal(token('c1'), '#338ced');
  heard.dispatchEvent(new Event(THEME_CHANGE));
  assert.equal(token('c1'), '#1b6cc8');
});

/** theme.js run on a page of its own */
function page(choice, { light = false, theme = 'dark' } = {}) {
  const system = Object.assign(new EventTarget(), { matches: light });
  const document = Object.assign(new EventTarget(), { documentElement: { dataset: { theme, themeChoice: choice } }, cookie: '' });
  const told = [];
  runInNewContext(readFileSync(new URL('../../public/js/theme.js', import.meta.url), 'utf8'),
    { document, matchMedia: () => system, dispatchEvent: event => told.push(event.type), Event, encodeURIComponent });
  const choose = value => {
    const event = new Event('change');
    Object.defineProperty(event, 'target', { value: { value, matches: () => true } });
    document.dispatchEvent(event);
  };
  const follow = matches => { system.matches = matches; system.dispatchEvent(new Event('change')); };
  return { data: document.documentElement.dataset, document, told, choose, follow };
}

test('"system" is painted as the system has it, and follows it', () => {
  const made = page('system', { light: true });
  assert.equal(made.data.theme, 'light');
  made.follow(false);
  assert.equal(made.data.theme, 'dark');
  assert.deepEqual(made.told, ['themechange', 'themechange']);
});

test('a chosen theme does not follow the system', () => {
  const made = page('dark');
  made.follow(true);
  assert.equal(made.data.theme, 'dark');
  assert.deepEqual(made.told, []);
});

test('a choice is painted, told and kept in the cookie', () => {
  const made = page('dark');
  made.choose('moss');
  assert.equal(made.data.theme, 'moss');
  assert.equal(made.data.themeChoice, 'moss');
  assert.match(made.document.cookie, /^theme=moss; path=\/; max-age=\d+; samesite=lax$/);
  assert.deepEqual(made.told, ['themechange']);
});
