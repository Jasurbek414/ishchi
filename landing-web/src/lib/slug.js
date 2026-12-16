export function toSeoSlug(raw) {
  if (!raw) return '';
  return String(raw)
    .trim()
    .toLowerCase()
    .replace(/o['‘’ʻ`]/g, 'o')
    .replace(/g['‘’ʻ`]/g, 'g')
    .replace(/['‘’ʻ`]/g, '')
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}
