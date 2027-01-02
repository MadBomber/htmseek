// The search itself as a point of the picture: a ball with a question mark, joined to every document, which is why they are
// there. In a large picture a line to each of them says little and is much, so there it is shown only when it is asked for.
import { count } from '../elements.js';

export const ASKED = 'asked'; // as a kind that can be hidden, see hidden.js
const FEW = 12; // documents up to which it is shown from the start

/** Whether it is in the picture of a drawing before the reader says anything of it */
export const few = ({ documents }) => documents.length <= FEW;

/** How many were found, and how many of them are there: "483 medical articles found; the first 60 are drawn" */
export function foundIn({ documents, total, exact }, wording) {
  const all = exact && total <= documents.length, number = `${exact ? '' : 'more than '}${count(total)} ${wording} found`;
  return all ? number : `${number}; the first ${count(documents.length)} ${documents.length === 1 ? 'is' : 'are'} drawn`;
}

/** The point for buildModel(): { label, tip }; null for a search for everything, which asks nothing.
 *  @param searched  what it asks, in words: the words first, then each filter   @param own  whether it is the reader's, and nobody sent it */
export function pointOf(searched, drawing, wording, own = true) {
  if (!searched.length) return null;
  const [title, ...lines] = searched;
  return { label: searched.join(', '), tip: { kind: own ? 'Your search' : 'What was searched for', title, lines: [...lines, foundIn(drawing, wording)] } };
}
