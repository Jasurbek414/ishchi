/**
 * Exports tabular data as a UTF-8 BOM CSV file so Microsoft Excel / LibreOffice opens
 * Uzbek apostrophes and Cyrillic characters cleanly without encoding garble.
 */
export function exportCsv(filename, headers, rows) {
  const escape = (cell) => {
    const str = cell == null ? '' : String(cell);
    return `"${str.replace(/"/g, '""')}"`;
  };
  const csv = [headers.map(escape).join(','), ...rows.map((r) => r.map(escape).join(','))].join('\n');
  const blob = new Blob([`\uFEFF${csv}`], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.click();
  URL.revokeObjectURL(url);
}
