// A text in Markdown as the drawer shows it: what it is made of, where its names are, and that nothing of it
// is read by the browser as anything but letters. Run by markdown_test.rb, or alone:
//   node --test test/htmseek/markdown_test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';

class Element extends EventTarget {
  constructor(tag) { super(); this.tag = tag; }
  children = []; style = { setProperty() {} }; dataset = {}; classList = { add() {}, remove() {}, toggle() {}, contains: () => false };
  append(...all) { this.children.push(...all); }
  setAttribute(name, value) { this[name] = value; }
  get text() { return this.children.map(child => child.text ?? child).join(''); }
  all() { return [this, ...this.children.flatMap(child => child instanceof Element ? child.all() : [])]; }
}
globalThis.location = { hash: '#/search/results' };
globalThis.Node = Element;
globalThis.document = {
  getElementById: () => null, addEventListener() {}, querySelector: () => null, querySelectorAll: () => [],
  createElement: tag => new Element(tag), createElementNS: (_, tag) => new Element(tag), body: new Element('body'), documentElement: { dataset: {}, style: {} }, head: new Element('head')
};
globalThis.addEventListener ??= () => {};

const { blocks, inline, lines, followed } = await import('../../public/js/markdown.js');
const { written, named, cut } = await import('../../public/js/drawer/markdown.js');

const draw = (text, names = []) => { const body = new Element('div'); body.append(...written(names.length ? names : [[text]], new Map([[1, 'plant']]))); return body; };
const tags = body => body.all().slice(1).map(one => one.tag);
const read = text => blocks(lines(text));

test('headings, paragraphs, lists, quotations, code and rules are what they are', () => {
  const made = read('# Ferns\n\nThey like\nshade.\n\n- one\n- two\n  more\n\n3. three\n4. four\n\n> said\n> twice\n\n```js\n<b>x</b>\n```\n\n---\n## Last ##');
  assert.deepEqual(made.map(one => one.type), ['heading', 'paragraph', 'list', 'list', 'quote', 'code', 'rule', 'heading']);
  assert.deepEqual([made[0].level, made[0].spans, made[7].spans[0].text], [1, [{ text: 'Ferns', at: 2 }], 'Last']);
  assert.deepEqual(made[1].spans.map(one => one.text), ['They like', '\n', 'shade.']);
  assert.deepEqual([made[2].ordered, made[2].items.length, made[2].items[1].map(one => one.text).join('')], [false, 2, 'two\n  more']);
  assert.deepEqual([made[3].ordered, made[3].start, made[3].items.length], [true, 3, 2]);
  assert.deepEqual(made[4].blocks[0].spans.map(one => one.text), ['said', '\n', 'twice']);
  assert.equal(made[5].text, '<b>x</b>');
});

test('every piece of text says where it stood', () => {
  const text = '## A *fern* and **two `x`** [mosses](https://example.org/m)\r\n\r\n> - in _shade_\n\\*not\\*';
  const leaves = spans => spans.flatMap(one => one.text != null ? [one] : leaves(one.children));
  const every = given => given.flatMap(one => one.blocks ? every(one.blocks) : leaves(one.spans ?? one.items.flat()));
  const found = every(read(text));
  assert.ok(found.length > 8);
  for (const { text: part, at } of found) assert.equal(text.slice(at, at + part.length), part);
});

test('emphasis, code and links are read, also inside one another; a word with _ is one word', () => {
  assert.deepEqual(inline('a **b *c* d** `d*e*`'), [{ text: 'a ', at: 0 }, { tag: 'strong', children: [{ text: 'b ', at: 4 }, { tag: 'em', children: [{ text: 'c', at: 7 }] }, { text: ' d', at: 9 }] },
    { text: ' ', at: 13 }, { tag: 'code', children: [{ text: 'd*e*', at: 15 }] }]);
  assert.deepEqual(inline('snake_case_name and 2 * 3 * 4'), [{ text: 'snake_case_name and 2 * 3 * 4', at: 0 }]);
  assert.deepEqual(inline('[the *site*](https://example.org/a_b "A title")')[0], { tag: 'a', href: 'https://example.org/a_b', children: [{ text: 'the ', at: 1 }, { tag: 'em', children: [{ text: 'site', at: 6 }] }] });
  assert.deepEqual(inline('\\*no\\*').map(one => one.text), ['*', 'no', '*']);
});

test('a link is followed only to the web', () => {
  for (const address of ['https://example.org/a?b=c#d', 'HTTP://example.org']) assert.ok(followed(address), address);
  for (const address of ['javascript:alert(1)', ' javascript:alert(1)', 'JaVaScRiPt:alert(1)', 'data:text/html,<script>alert(1)</script>', 'vbscript:x', 'file:///etc/passwd', '//example.org', '/api/forget',
    'notes.md', '', 'https://', 'https://a b', 'https://x"onmouseover="alert(1)', 'java\tscript:alert(1)', 'https://example.org/\njavascript:alert(1)']) assert.ok(!followed(address), address);
});

// Whatever a document says: it is a stranger's text
const HOSTILE = [
  '<script>alert(1)</script>',
  '<img src=x onerror=alert(1)>',
  '<img src="x" onerror="alert(1)">\n\n<div onclick="alert(1)">\n<iframe src="javascript:alert(1)"></iframe>\n</div>',
  '[x](javascript:alert(1))',
  '[x](JAVASCRIPT:alert(1))',
  '[x]( javascript:alert(1) )',
  '[x](<javascript:alert(1)>)',
  '[x](data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==)',
  '[x](vbscript:msgbox(1))',
  '![x](https://tracker.example.org/who.png)',
  '![x](x "y" onerror=alert(1))',
  '[![x](https://tracker.example.org/who.png)](https://example.org)',
  '<a href="javascript:alert(1)">x</a>',
  '<svg onload=alert(1)>',
  '<style>*{display:none}</style>',
  '# <script>alert(1)</script>',
  '- <script>alert(1)</script>\n- [x](javascript:alert(1))',
  '> <script>alert(1)</script>',
  '```\n<script>alert(1)</script>\n```',
  '`<script>alert(1)</script>`',
  '**<script>alert(1)</script>**',
  '[<script>alert(1)</script>](https://example.org)',
  '[x](https://example.org/"onmouseover="alert(1))',
  '&lt;script&gt;alert(1)&lt;/script&gt; &#x3C;script&#x3E;',
  '<!-- --><script>alert(1)</script>',
  '<javascript:alert(1)>'
];
const ALLOWED = new Set(['p', 'h4', 'h5', 'h6', 'ul', 'ol', 'li', 'blockquote', 'pre', 'code', 'strong', 'em', 'a', 'hr']);

test('nothing of a text becomes an element that the text chose, an address that is not of the web, or a picture', () => {
  for (const text of HOSTILE) {
    const body = draw(text);
    for (const one of body.all().slice(1)) {
      assert.ok(ALLOWED.has(one.tag), `${one.tag} from ${text}`);
      assert.deepEqual(Object.keys(one).filter(key => /^(on|src|srcset|innerHTML|outerHTML|style$)/i.test(key) && key !== 'style'), [], text);
      if (one.tag === 'a') assert.match(one.href, /^https?:\/\/[^\s"<>]+$/i, text);
      else assert.equal(one.href, undefined, text);
    }
  }
});

test('HTML and a link that may not be followed come out as the letters they are', () => {
  for (const text of ['<script>alert(1)</script>', '<img src=x onerror=alert(1)>', '[x](javascript:alert(1))', '<div onclick="alert(1)">raw</div>', '![x](https://tracker.example.org/who.png)']) {
    const body = draw(text);
    assert.deepEqual(tags(body), ['p'], text);
    assert.equal(body.text, text);
  }
});

test('a link to the web opens elsewhere and says nothing of where it came from', () => {
  const link = draw('See [the site](https://example.org/a).').all().find(one => one.tag === 'a');
  assert.deepEqual([link.href, link.target, link.rel, link.text], ['https://example.org/a', '_blank', 'noopener noreferrer nofollow', 'the site']);
});

test('the names that the server found stay where they were, also across a sign', () => {
  const pieces = [['## The '], ['fern', 1], [' bed\n\nA **royal '], ['fern', 1], ['** and a [fern](https://example.org) and `fern`.']];
  assert.deepEqual(named(pieces).names, [{ from: 7, to: 11, id: 1 }, { from: 27, to: 31, id: 1 }]);
  const body = draw('', pieces), names = body.all().filter(one => one.role === 'button');
  assert.deepEqual(tags(body).filter(tag => tag !== 'span'), ['h4', 'p', 'strong', 'a', 'code']);
  assert.deepEqual(names.map(one => one.text), ['fern', 'fern']);
  assert.equal(body.text, 'The fern bedA royal fern and a fern and fern.');
  assert.deepEqual(cut({ text: 'al fern', at: 23 }, [{ from: 20, to: 25, id: 2 }, { from: 26, to: 40, id: 1 }]), [['al', 2], [' '], ['fern', 1]]);
});

// Issue 84: 120 KB of unclosed signs in one line took 7 seconds, and four times as long for twice as many
test('a line of more than 2,000 letters is one piece of text, however many signs it has', () => {
  const line = '*a '.repeat(40000), began = performance.now();
  assert.deepEqual(inline(line, 5), [{ text: line, at: 5 }]);
  assert.equal(draw(`${line}\n\n# ${line}`).text, line + line.trimEnd());
  assert.deepEqual(tags(draw(`short *one*\n${line}`)), ['p', 'em']);
  assert.ok(performance.now() - began < 5000, `it took ${performance.now() - began} ms`);
  assert.equal(inline('*a* '.repeat(500)).filter(one => one.tag === 'em').length, 500, 'one of 2,000 is read');
  assert.deepEqual(inline(`${'*a* '.repeat(500)}b`), [{ text: `${'*a* '.repeat(500)}b`, at: 0 }]);
});

// Issue 84: a line of 10,000 > was a RangeError, and the drawer stayed empty
test('quotation deeper than 20 levels is a paragraph', () => {
  const depth = made => made[0]?.type === 'quote' ? 1 + depth(made[0].blocks) : 0;
  const inmost = made => made[0]?.type === 'quote' ? inmost(made[0].blocks) : made;
  assert.equal(depth(read(`${'>'.repeat(20)} said`)), 20);
  assert.deepEqual(inmost(read(`${'> '.repeat(20)}said`)), [{ type: 'paragraph', spans: [{ text: 'said', at: 40 }] }]);
  assert.deepEqual(inmost(read(`${'>'.repeat(23)} *said*\n${'>'.repeat(23)} twice`)).map(one => [one.type, one.spans[0].text]), [['paragraph', '>>> '], ['paragraph', '>>> twice']]);
  const began = performance.now(), many = '>'.repeat(10000);
  assert.equal(depth(read(many)), 20);
  assert.equal(draw(`${many}\n\nafter`).text, `${'>'.repeat(9980)}after`);
  assert.ok(performance.now() - began < 5000, `it took ${performance.now() - began} ms`);
});

test('what is not known stays as it was written', () => {
  for (const text of ['| a | b |\n|---|---|', 'Title\n=====', 'a <https://example.org> b', '#no heading', '1.no item']) assert.equal(draw(text).text, text);
});
