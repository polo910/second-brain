// Cutting texts to a length limit without breaking characters: a plain
// `.slice()` can split an emoji (a UTF-16 surrogate pair) and leave half
// of it, which shows as "�" in a push, a tile or a title.

/** [text] if it fits in [max] UTF-16 units, else cut on a character
 *  boundary, trailing spaces dropped, with "…" (the result fits [max]). */
export function clip(text: string, max: number): string {
  if (text.length <= max) return text;
  let end = max - 1;
  const last = text.charCodeAt(end - 1);
  if (last >= 0xd800 && last <= 0xdbff) end--; // high surrogate: keep the pair together
  return text.slice(0, end).trimEnd() + "…";
}
