// One tooltip at a time. There are two kinds (anchored.js, following.js) and neither knows the other: each says here
// how it is taken away, and takes the other away when it shows. Escape takes both away.
const kinds = new Map();

/** Says how the tooltip of a kind is taken away */
export const kind = (name, hide) => { kinds.set(name, hide); };

/** Takes away every tooltip but that of one kind */
export function only(name) {
  for (const [other, hide] of kinds) if (other !== name) hide();
}

/** Takes away every tooltip */
export const none = () => only(null);
