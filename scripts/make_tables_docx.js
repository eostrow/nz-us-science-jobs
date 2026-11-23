// Build outputs/article/tables/Tables_S5-S7_full_time.docx from the Table S5-S7 CSVs and captions.md.
// Usage (from the repo root): node scripts/make_tables_docx.js outputs/article/tables outputs/article/captions.md outputs/article/tables/Tables_S5-S7_full_time.docx
// Needs Node.js and the docx package (npm install docx).
const fs = require('fs');
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, WidthType, AlignmentType,
        BorderStyle, PageOrientation, ShadingType } = require('docx');
const [ , , tabDir, capFile, outFile] = process.argv;

function parseCSV(txt) {
  const rows = []; let row = [], f = '', q = false;
  for (let i = 0; i < txt.length; i++) {
    const c = txt[i];
    if (q) { if (c === '"' && txt[i + 1] === '"') { f += '"'; i++; } else if (c === '"') q = false; else f += c; }
    else if (c === '"') q = true;
    else if (c === ',') { row.push(f); f = ''; }
    else if (c === '\n') { row.push(f); rows.push(row); row = []; f = ''; }
    else if (c !== '\r') f += c;
  }
  if (f.length || row.length) { row.push(f); rows.push(row); }
  const h = rows.shift();
  return rows.filter(r => r.length === h.length).map(r => Object.fromEntries(h.map((k, i) => [k, r[i]])));
}
const caps = {};
fs.readFileSync(capFile, 'utf8').split(/^## /m).slice(1).forEach(b => {
  const [name, ...rest] = b.split('\n'); caps[name.trim()] = rest.join(' ').trim();
});
const n0 = x => Number(x).toLocaleString('en-US');
const n1 = x => Number(x).toFixed(1);
const n2 = x => (x === 'NA' || x === '') ? '' : Number(x).toFixed(2);

const FONT = 'Arial', SZ = 18;   // 9 pt
const thin = { style: BorderStyle.SINGLE, size: 4, color: '000000' };
const none = { style: BorderStyle.NONE, size: 0, color: 'FFFFFF' };
function cell(text, width, { bold = false, right = false, top = false, bottom = false, shade = false } = {}) {
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    borders: { top: top ? thin : none, bottom: bottom ? thin : none, left: none, right: none },
    shading: shade ? { type: ShadingType.CLEAR, color: 'auto', fill: 'F2F2F2' } : undefined,
    margins: { top: 40, bottom: 40, left: 80, right: 80 },
    children: [new Paragraph({ alignment: right ? AlignmentType.RIGHT : AlignmentType.LEFT,
      children: [new TextRun({ text: String(text), bold, font: FONT, size: SZ })] })],
  });
}
function table(headers, widths, rows, rightCols) {
  const hdr = new TableRow({ tableHeader: true, children: headers.map((h, i) =>
    cell(h, widths[i], { bold: true, right: rightCols.includes(i), top: true, bottom: true })) });
  const body = rows.map((r, k) => new TableRow({ children: r.cells.map((t, i) =>
    cell(t, widths[i], { bold: r.bold, right: rightCols.includes(i), top: r.rule, bottom: k === rows.length - 1, shade: r.shade })) }));
  return new Table({ width: { size: widths.reduce((a, b) => a + b), type: WidthType.DXA }, columnWidths: widths, rows: [hdr, ...body] });
}
function captionPara(text) {
  const m = text.match(/^(Table S\d+\.)(.*)$/s);
  return new Paragraph({ spacing: { after: 120 }, children: [
    new TextRun({ text: m[1], bold: true, font: FONT, size: 20 }), new TextRun({ text: m[2], font: FONT, size: 20 })] });
}
const strip = s => s.replace(/^Subtotal: /, '');

// Table S5
const s6 = parseCSV(fs.readFileSync(`${tabDir}/TableS5_us_instructional_staff_full_time.csv`, 'utf8'));
const t6 = table(['Category', 'Staff', 'Full-time', '% full-time', '% of all instructional staff'],
  [4360, 1150, 1150, 1200, 1500],
  s6.map(r => ({ cells: [r.row_type === 'category' ? '   ' + r.category : strip(r.category), n0(r.total), n0(r.full_time), n1(r.pct_full_time), n1(r.pct_of_all)],
                 bold: r.row_type !== 'category', rule: r.row_type === 'total', shade: r.row_type === 'subtotal' })), [1, 2, 3, 4]);
// Table S6
const s7 = parseCSV(fs.readFileSync(`${tabDir}/TableS6_nz_university_staff_full_time.csv`, 'utf8'));
const t7 = table(['Designation', 'Staff', 'Full-time', '% full-time', '% of all staff', 'Mean FTE, staff not full-time'],
  [3260, 1000, 1000, 1100, 1100, 1900],
  s7.map(r => ({ cells: [r.row_type === 'category' && !['Research staff', 'General (non-academic) staff'].includes(r.category) ? '   ' + r.category : strip(r.category),
                          n0(r.total), n0(r.full_time), n1(r.pct_full_time), n1(r.pct_of_all), n2(r.mean_fte_not_full_time)],
                 bold: r.row_type !== 'category', rule: r.row_type === 'total', shade: r.row_type === 'subtotal' })), [1, 2, 3, 4, 5]);
// Table S7 (landscape)
const s8 = parseCSV(fs.readFileSync(`${tabDir}/TableS7_full_time_nz_vs_us.csv`, 'utf8'));
const t8 = table(['Comparison', 'New Zealand category', 'n', '% full-time', 'United States category', 'n', '% full-time'],
  [2300, 2700, 900, 1100, 3100, 1000, 1100],
  s8.map(r => ({ cells: [r.comparison, r.nz_categories, n0(r.n_nz), n1(r.pct_full_time_nz), r.us_categories, n0(r.n_us), n1(r.pct_full_time_us)],
                 bold: r.comparison.startsWith('All ') || r.comparison.startsWith('Professors to'), rule: false, shade: r.comparison.startsWith('All ') || r.comparison.startsWith('Professors to') })), [2, 3, 5, 6]);

const portrait = { page: { size: { width: 12240, height: 15840 }, margin: { top: 1440, bottom: 1440, left: 1440, right: 1440 } } };
const landscape = { page: { size: { width: 12240, height: 15840, orientation: PageOrientation.LANDSCAPE }, margin: { top: 1440, bottom: 1440, left: 1440, right: 1440 } } };
const sp = () => new Paragraph({ spacing: { after: 360 }, children: [] });
const doc = new Document({ sections: [
  { properties: portrait, children: [captionPara(caps.TableS5_us_instructional_staff_full_time), t6, sp(),
                                     captionPara(caps.TableS6_nz_university_staff_full_time), t7] },
  { properties: landscape, children: [captionPara(caps.TableS7_full_time_nz_vs_us), t8] },
] });
Packer.toBuffer(doc).then(b => fs.writeFileSync(outFile, b));
