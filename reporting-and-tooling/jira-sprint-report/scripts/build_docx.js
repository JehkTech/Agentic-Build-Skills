// Builds Sprint_Report.docx from report_data.json (produced by build_report.py)
// Usage: node build_docx.js report_data.json output.docx

const fs = require("fs");
const {
  Document, Packer, Paragraph, TextRun, HeadingLevel, Table, TableRow,
  TableCell, WidthType, ShadingType, BorderStyle, AlignmentType,
} = require("docx");

const [, , inputPath, outputPath] = process.argv;
const payload = JSON.parse(fs.readFileSync(inputPath, "utf8"));
const { data, sprint_name, sprint_window, generated_at } = payload;

const COLORS = {
  header: "1F2937",
  qa: "0F766E",
  progress: "1D4ED8",
  todo: "6B7280",
  done: "059669",
  tableHeader: "E5E7EB",
};

function heading(text, level, color) {
  return new Paragraph({
    heading: level,
    spacing: { before: 300, after: 150 },
    children: [new TextRun({ text, bold: true, color: color || COLORS.header })],
  });
}

function para(text, opts = {}) {
  return new Paragraph({
    spacing: { after: 100 },
    children: [new TextRun({ text, ...opts })],
  });
}

function cell(text, opts = {}) {
  return new TableCell({
    width: { size: opts.width || 20, type: WidthType.PERCENTAGE },
    shading: opts.header ? { type: ShadingType.CLEAR, fill: COLORS.tableHeader } : undefined,
    children: [new Paragraph({
      children: [new TextRun({ text: String(text), bold: !!opts.header })],
    })],
  });
}

function detailTable(items) {
  const widths = [12, 46, 12, 15, 15];
  const headerRow = new TableRow({
    children: ["Key", "Summary", "Priority", "Created", "Due"].map((h, idx) =>
      cell(h, { header: true, width: widths[idx] })
    ),
  });
  const rows = items.map((i) => new TableRow({
    children: [
      cell(i.key, { width: widths[0] }),
      cell(i.summary, { width: widths[1] }),
      cell(i.priority || "—", { width: widths[2] }),
      cell(fmtDate(i.created), { width: widths[3] }),
      cell(fmtDate(i.duedate), { width: widths[4] }),
    ],
  }));
  return new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    columnWidths: widths.map((w) => w * 90),
    rows: [headerRow, ...rows],
  });
}

function fmtDate(d) {
  if (!d) return "—";
  const dt = new Date(d);
  if (isNaN(dt)) return d.slice(0, 10);
  return dt.toLocaleDateString("en-US", { month: "short", day: "2-digit", year: "numeric" });
}

const ISSUE_TYPE_ORDER = ["Bug", "Feature", "Task", "Request"];

function renderDetailSection(title, color, statusKey) {
  const children = [heading(title, HeadingLevel.HEADING_2, color)];
  const byType = data.detail[statusKey] || {};
  const types = Object.keys(byType);
  if (types.length === 0) {
    children.push(para("Nothing here right now.", { italics: true }));
    return children;
  }
  children.push(para("Sorted by priority (Highest → Lowest), then soonest due date.", { italics: true, size: 20 }));
  for (const t of ISSUE_TYPE_ORDER.filter((x) => byType[x])) {
    children.push(heading(`${t} (${byType[t].length})`, HeadingLevel.HEADING_3));
    children.push(detailTable(byType[t]));
    children.push(new Paragraph({ text: "", spacing: { after: 150 } }));
  }
  return children;
}

function renderTodoSection() {
  const children = [heading("To-Do — Not started (lowest priority for now)", HeadingLevel.HEADING_2, COLORS.todo)];
  if (data.todo_total === 0) {
    children.push(para("Nothing in To-Do.", { italics: true }));
    return children;
  }
  children.push(para("Counts only — no individual items listed.", { italics: true, size: 20 }));
  const priorities = ["Highest", "High", "Medium", "Low", "Lowest"];
  const widths = [22, 15, 15, 16, 12, 12, 8];
  const headerRow = new TableRow({
    children: ["Type", ...priorities, "Total"].map((h, idx) => cell(h, { header: true, width: widths[idx] })),
  });
  const rows = [];
  for (const t of ISSUE_TYPE_ORDER.filter((x) => data.todo_counts[x])) {
    const pr = data.todo_counts[t];
    const total = Object.values(pr).reduce((a, b) => a + b, 0);
    rows.push(new TableRow({
      children: [
        cell(t, { width: widths[0] }),
        ...priorities.map((p, idx) => cell(pr[p] || 0, { width: widths[idx + 1] })),
        cell(total, { width: widths[6] }),
      ],
    }));
  }
  children.push(new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    columnWidths: widths.map((w) => w * 90),
    rows: [headerRow, ...rows],
  }));
  children.push(new Paragraph({ text: "", spacing: { after: 100 } }));
  children.push(para(`Total To-Do: ${data.todo_total}`, { bold: true }));
  return children;
}

const doc = new Document({
  sections: [{
    properties: {
      page: { size: { width: 12240, height: 15840 } }, // US Letter
    },
    children: [
      new Paragraph({
        heading: HeadingLevel.TITLE,
        children: [new TextRun({ text: `Sprint Report — ${sprint_name}`, bold: true })],
      }),
      para(`Generated: ${generated_at}`, { italics: true, size: 20 }),
      sprint_window ? para(`Sprint window: ${sprint_window}`, { italics: true, size: 20 }) : para(""),

      heading("Summary", HeadingLevel.HEADING_2),
      para(`QA Testing (needs your testing): ${data.counts["QA Testing"]}`),
      para(`In Progress (watch list): ${data.counts["In Progress"]}`),
      para(`To-Do (not started): ${data.todo_total}`),
      para(`Done: ${data.done_count}`),

      ...renderDetailSection("QA Testing — Ready for your testing", COLORS.qa, "QA Testing"),
      ...renderDetailSection("In Progress — Watch list", COLORS.progress, "In Progress"),
      ...renderTodoSection(),

      new Paragraph({ text: "", spacing: { before: 300 } }),
      para(`${data.done_count} issue(s) completed this sprint (not itemized).`, { italics: true, size: 20 }),
      para("This report is anonymized — no assignee names are included.", { italics: true, size: 20 }),
    ],
  }],
});

Packer.toBuffer(doc).then((buf) => {
  fs.writeFileSync(outputPath, buf);
  console.error(`Wrote ${outputPath}`);
});
