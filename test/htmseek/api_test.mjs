// That every request of the page goes to its collection
import test from 'node:test';
import assert from 'node:assert/strict';

globalThis.document = {
  getElementById: id => id === 'htmseek' ? { textContent: '{"collection":{"slug":"sleep","path":"/c/sleep"}}' } : null,
  querySelector: () => null, body: { dataset: {} }, documentElement: { dataset: {} },
};
const { get, manifest, scoped } = await import('../../public/js/api.js');

test('an address is the collection’s', () => {
  assert.equal(manifest.collection.slug, 'sleep');
  assert.equal(scoped('/sources'), '/c/sleep/sources');
});

test('what is asked for is asked of the collection', async () => {
  const asked = [];
  globalThis.fetch = async url => { asked.push(url); return { ok: true, status: 200, headers: new Map(), json: async () => ({ fine: true }) }; };
  assert.deepEqual(await get('/api/results'), { fine: true });
  assert.deepEqual(asked, ['/c/sleep/api/results']);
});
