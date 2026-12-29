// What the charts share: colours by name, which draw() puts in (see charts.js), words and sizes.
import { count, plural } from '../ui.js';

export const INK = 'var(--ink)', INK2 = 'var(--ink-2)', FIELD = 'var(--field)', ARTICLE = 'var(--document)', TAG = 'var(--tag)',
  GREY = 'var(--proposition)', SPAN = 'var(--line-strong)';
export const DIM = .35; // of what is not chosen, beside what is

export const capital = text => text.charAt(0).toUpperCase() + text.slice(1);
export const list = words => words.length < 2 ? words.join('') : `${words.slice(0, -1).join(', ')} and ${words.at(-1)}`;
export { count, plural };
export { day } from '../ui.js';

let pen;
/** @returns the width of text in the charts' font */
export function measure(text, size = 12, weight = 400) {
  pen ??= document.createElement('canvas').getContext('2d');
  pen.font = `${weight} ${size}px Archivo, system-ui, sans-serif`;
  return pen.measureText(text).width;
}

/** Cuts text to a width, at a word when it can. */
export function fit(text, width, size = 12, weight = 400) {
  if (measure(text, size, weight) <= width) return text;
  let cut = text;
  while (cut.length > 1 && measure(`${cut}…`, size, weight) > width) cut = cut.slice(0, -1);
  const word = cut.lastIndexOf(' ');
  return `${(word > cut.length * .6 ? cut.slice(0, word) : cut).trimEnd()}…`;
}
