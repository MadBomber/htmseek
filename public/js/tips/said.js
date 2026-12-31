// What a tooltip says of a control that does something, standing in the page: a title attribute was part of the
// element, so a screen reader had it whenever it came to the control; a tooltip is tied to its thing only while it
// shows. Where the tooltip says what will happen ("Remove this page, and the memory made of it"), the same words
// stand here, hidden, and the control refers to them with aria-describedby all the time. One element for each text.
const ids = new Map();
let holder = null;

/** The id of the hidden element that says text, made when there is none; nothing where there is no page.
 *  @returns String or null */
export function said(text) {
  const body = globalThis.document?.body;
  if (!text || typeof body?.append !== 'function') return null;
  holder ??= Object.assign(document.createElement('div'), { id: 'tips-said', hidden: true });
  if (!holder.isConnected) body.append(holder);
  if (!ids.has(text)) {
    ids.set(text, `said-${ids.size + 1}`);
    holder.append(Object.assign(document.createElement('span'), { id: ids.get(text), textContent: text }));
  }
  return ids.get(text);
}

// Turbo may have put another body in the place of the one it was in
globalThis.document?.addEventListener?.('turbo:render', () => { if (holder && !holder.isConnected) document.body.append(holder); });
