// A text that is written in Markdown, read into what it is made of: headings, paragraphs, lists,
// quotations, code, emphasis and links. Nothing here makes an element: who draws it puts every
// letter in as text (drawer/markdown.js). HTML in the text is letters like any others, a picture is
// not asked for, and a link leads to http or https or is no link. What is not known here stays
// as it was written.
//
// Each piece of text is a part of the text as it was given, and says where it began there (at),
// so that what the server found at a place of the text is still at that place.
//
//   blocks(lines('# Ferns\n\nThey like *shade*.'))
//   => [{ type: 'heading', level: 1, spans: [{ text: 'Ferns', at: 2 }] },
//       { type: 'paragraph', spans: [{ text: 'They like ', at: 9 }, { tag: 'em', children: [{ text: 'shade', at: 20 }] }, { text: '.', at: 26 }] }]

const WEB = /^https?:\/\/[^\s<>"'`\\]+$/i;

/** Whether a link of a text may be followed: only one to the web */
export const followed = address => WEB.test(address);

/** The lines of a text, each with where it begins: [{ text, at }] */
export function lines(text) {
  let at = 0;
  return text.split('\n').map(line => { const one = { text: line.replace(/\r$/, ''), at }; at += line.length + 1; return one; });
}

const FENCE = /^ {0,3}(`{3,}|~{3,})/, HEADING = /^ {0,3}(#{1,6})[ \t]+/, RULE = /^ {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$/;
const QUOTE = /^ {0,3}>[ \t]?/, ITEM = /^[ \t]*(?:[-*+]|(\d{1,9})[.)])[ \t]+/;

// A text of a stranger must not cost who reads it: a longer line is one piece of text, as each unclosed sign
// is looked for to the end of its line, and quotation that goes deeper is a paragraph, as each level is a call.
const LONG = 2000, DEEP = 20;

const cut = ({ text, at }, by) => ({ text: text.slice(by), at: at + by });
const blank = line => !line.text.trim();
const begins = line => [FENCE, HEADING, RULE, QUOTE, ITEM].some(sign => sign.test(line.text));

/** The spans of some lines that are read as one */
const together = given => given.flatMap((line, i) => [...(i ? [{ text: '\n', at: line.at - 1 }] : []), ...inline(line.text, line.at)]);

/** @param given lines, see lines()
 *  @return [{ type: 'heading', level, spans } | { type: 'paragraph', spans } | { type: 'list', ordered, start, items: [spans] }
 *           | { type: 'quote', blocks } | { type: 'code', text } | { type: 'rule' }]
 *  @param depth how many quotations it is in */
export function blocks(given, depth = 0) {
  const made = [];
  let i = 0;
  const while_ = test => { const from = i; while (i < given.length && test(given[i], i - from)) i++; return given.slice(from, i); };
  while (i < given.length) {
    const line = given[i], { text } = line, fence = text.match(FENCE), heading = text.match(HEADING), item = text.match(ITEM);
    if (blank(line)) i++;
    else if (fence) {
      i++;
      made.push({ type: 'code', text: while_(one => !one.text.trimStart().startsWith(fence[1])).map(one => one.text).join('\n') });
      i++;
    } else if (heading) {
      const rest = cut(line, heading[0].length);
      made.push({ type: 'heading', level: heading[1].length, spans: inline(rest.text.replace(/[ \t]+#+[ \t]*$/, '').trimEnd(), rest.at) });
      i++;
    } else if (RULE.test(text)) { made.push({ type: 'rule' }); i++; }
    else if (QUOTE.test(text) && depth < DEEP) made.push({ type: 'quote', blocks: blocks(while_(one => QUOTE.test(one.text)).map(one => cut(one, one.text.match(QUOTE)[0].length)), depth + 1) });
    else if (item) made.push(list(while_((one, n) => !blank(one) && (n === 0 || ITEM.test(one.text) || !begins(one))), item[1]));
    else made.push({ type: 'paragraph', spans: together(while_((one, n) => !blank(one) && (n === 0 || !begins(one)))) });
  }
  return made;
}

/** A list of the lines of its items. A line that begins no item goes on with the one before */
function list(given, first) {
  const items = [];
  for (const line of given) {
    const sign = line.text.match(ITEM);
    if (sign) items.push([cut(line, sign[0].length)]); else items.at(-1).push(line);
  }
  return { type: 'list', ordered: first !== undefined, start: Number(first ?? 1), items: items.map(together) };
}

const word = letter => letter !== undefined && /[\p{L}\p{N}_]/u.test(letter);

// What a sign in a line may begin. Each rule: the sign as it stands at a place, and what it is then.
// m.indices says where each part is in the line.
const RULES = [
  // \* is a star
  [/\\([!-/:-@[-`{-~])/dy, (m, at) => [{ text: m[1], at: at + m.indices[1][0] }]],
  [/(`+)(?!`)(.+?)(?<!`)\1(?!`)/dy, (m, at) => [{ tag: 'code', children: [{ text: m[2], at: at + m.indices[2][0] }] }]],
  // A picture would tell a stranger's server who reads: it stays as it was written
  [/!\[[^\]]*\]\([^)]*\)/dy, (m, at) => [{ text: m[0], at: at + m.index }]],
  [/\[((?:[^\]\\]|\\.)+)\]\(\s*<?([^()\s<>]*)>?(?:\s+"[^"]*")?\s*\)/dy, (m, at) =>
    followed(m[2]) ? [{ tag: 'a', href: m[2], children: inline(m[1], at + m.indices[1][0]) }] : [{ text: m[0], at: at + m.index }]],
  [/(\*\*|__)(?=\S)(.+?)(?<=\S)\1/dy, (m, at) => [{ tag: 'strong', children: inline(m[2], at + m.indices[2][0]) }]],
  [/([*_])(?=\S)(.+?)(?<=\S)\1/dy, (m, at) => [{ tag: 'em', children: inline(m[2], at + m.indices[2][0]) }]]
];

/** The sign at a place of a line, read: { spans, end }; nothing when what stands there is a letter like the others */
function sign(text, i, at) {
  for (const [rule, read] of RULES) {
    rule.lastIndex = i;
    const m = rule.exec(text);
    if (!m) continue;
    // snake_case is one word
    const end = rule.lastIndex; // reading what is inside uses the same rules
    if (m[1]?.[0] === '_' && m[0][0] === '_' && (word(text[i - 1]) || word(text[end]))) continue;
    return { spans: read(m, at), end };
  }
  return null;
}

/** @param text a line, or a part of one
 *  @param at where it begins in the whole text
 *  @return [{ text, at } | { tag: 'strong' | 'em' | 'code' | 'a', href, children }]; of a line of more than 2,000 letters one text */
export function inline(text, at = 0) {
  if (text.length > LONG) return [{ text, at }];
  const made = [];
  let plain = 0, i = 0;
  const letters = to => { if (to > plain) made.push({ text: text.slice(plain, to), at: at + plain }); };
  while (i < text.length) {
    const found = '\\`![*_'.includes(text[i]) ? sign(text, i, at) : null;
    if (!found) { i++; continue; }
    letters(i);
    made.push(...found.spans);
    i = plain = found.end;
  }
  letters(text.length);
  return made;
}
