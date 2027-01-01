// The page Preferences: how tall the reader's pointer is, and where a tooltip goes that follows it. The browser
// keeps both (tips/pointer.js). A stand-in pointer of that height is drawn at the real one, so that the two can be
// compared, and the page has one tooltip of each kind to try.
import { keep, pointer, CHANGED, USUAL } from './tips/pointer.js'; // the height is in CSS pixels as the zoom is now: see there
import { WIDE } from './tips/place.js';
import { follow, unfollow } from './tips.js';

const SVG = 'http://www.w3.org/2000/svg';
const ARROW = 'M1 1 L1 19 L5.5 15 L8.6 22.4 L11.4 21.2 L8.3 14 L14.5 14 Z'; // in a field of 16 by 24, its tip at the top left
const EXAMPLE = { kind: 'An example', title: 'A tooltip that follows the pointer', lines: ['It keeps clear of a pointer of the height you set.'] };

/** The outline, once for the page */
function outline() {
  const there = document.getElementById('standin');
  if (there) return there;
  const made = document.createElementNS(SVG, 'svg'), path = document.createElementNS(SVG, 'path');
  made.id = 'standin';
  made.setAttribute('viewBox', '0 0 16 24');
  made.setAttribute('aria-hidden', 'true');
  path.setAttribute('d', ARROW);
  made.append(path);
  return document.body.appendChild(made);
}

const moved = (standin, x, y) => { standin.style.transform = `translate(${x}px, ${y}px)`; };

/** Writes what holds now into the form and onto the outline */
export function shown(form, standin, { size, place } = pointer()) {
  form.elements.size.value = size;
  form.elements.place.value = place;
  form.elements.shown.value = `${size} px`; // the slider ends at 160; a pointer set at a larger zoom may be taller here
  standin.style.height = `${size}px`;
  standin.style.width = `${size * WIDE}px`;
  standin.toggleAttribute('hidden', !form.elements.standin.checked);
}

let ready = null; // { form, page }: the form that is listened to, and what ends the listening

/** Listens no longer to what outlives the page, once its form is gone */
function leave() {
  if (!ready || ready.form.isConnected) return;
  ready.page.abort();
  ready = null;
}

function start() {
  leave();
  const form = document.getElementById('pointer'), field = document.getElementById('follows');
  if (!form || ready) return;
  const page = new AbortController(), { signal } = page;
  ready = { form, page };
  const standin = outline(), show = () => shown(form, standin);
  form.addEventListener('input', () => { keep({ size: Number(form.elements.size.value), place: form.elements.place.value }); show(); });
  form.elements.usual.addEventListener('click', () => { keep({ size: null, place: USUAL.place }); show(); });
  addEventListener(CHANGED, show, { signal });
  // until the pointer has moved, the outline lies in the field where a tooltip is tried
  const at = field.getBoundingClientRect();
  moved(standin, at.left + 24, at.top + 24);
  document.addEventListener('mousemove', event => moved(standin, event.clientX, event.clientY), { passive: true, signal });
  field.addEventListener('pointerenter', event => { if (event.pointerType !== 'touch') follow(EXAMPLE); });
  field.addEventListener('pointerleave', unfollow);
  show();
}

start();
document.addEventListener('turbo:load', start);
document.addEventListener('turbo:render', leave);
