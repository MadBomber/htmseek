// Where the keyboard is after a part of the page was drawn anew
import test from 'node:test';
import assert from 'node:assert/strict';

const body = {};
globalThis.document = { activeElement: body, body };
const { keepingFocus } = await import('../../public/js/focus.js');

const button = (text, filter) => ({ tagName: 'BUTTON', textContent: text, dataset: filter ? { filter } : {}, getAttribute: () => null, focus() { document.activeElement = this; } });
const part = (...controls) => ({ controls, contains(one) { return this.controls.includes(one); }, querySelectorAll() { return this.controls; } });
// as a browser does: what is taken away loses the focus
const redraw = (place, ...controls) => () => { if (place.contains(document.activeElement)) document.activeElement = body; place.controls = controls; return 'drawn'; };

test('the same control gets it again, whatever its number says now', () => {
  const place = part(button('Hall 5', 'facet.room.hall'), button('Attic 1', 'facet.room.attic'));
  document.activeElement = place.controls[1];
  const now = [button('Attic 9', 'facet.room.attic'), button('Hall 2', 'facet.room.hall')];
  assert.equal(keepingFocus([part(), place], redraw(place, ...now)), 'drawn');
  assert.equal(document.activeElement, now[0]);
});

test('when it is gone, the one in its place gets it, and then what else there is', () => {
  const place = part(button('a'), button('b')), otherwise = button('field');
  document.activeElement = place.controls[1];
  const left = button('a');
  keepingFocus([place], redraw(place, left), otherwise);
  assert.equal(document.activeElement, left);
  keepingFocus([place], redraw(place), otherwise);
  assert.equal(document.activeElement, otherwise);
});

test('a focus that is elsewhere, or that went elsewhere meanwhile, stays there', () => {
  const place = part(button('a')), other = button('other');
  document.activeElement = other;
  keepingFocus([place], redraw(place, button('a')));
  assert.equal(document.activeElement, other);
  document.activeElement = place.controls[0];
  keepingFocus([place], () => other.focus());
  assert.equal(document.activeElement, other);
});
