import Foundation

public enum EditorHTMLBuilder {
    public static func buildHTML(initialTheme: AppTheme, initialMode: EditorMode) -> String {
        return #"""
<!DOCTYPE html>
<html lang="zh-CN" data-theme="\#(initialTheme.rawValue)">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<style>
  :root[data-theme="dark"] {
    --bg: #272727;
    --fg: #ebebeb;
    --muted: #929292;
    --subtle: #686868;
    --code-bg: #1d1d1d;
    --border: #383838;
    --table-alt: #222222;
    --quote-border: #4a4a4a;
    --accent: #4da3ff;
    --selection: rgba(77, 163, 255, 0.25);
    --kw: #ff7b72;
    --str: #a5d6ff;
    --cmt: #8b949e;
    --num: #79c0ff;
    color-scheme: dark;
  }

  :root[data-theme="light"] {
    --bg: #ffffff;
    --fg: #1f2328;
    --muted: #656d76;
    --subtle: #9ca3af;
    --code-bg: #f5f6f8;
    --border: #e5e7eb;
    --table-alt: #fafbfc;
    --quote-border: #d0d7de;
    --accent: #0969da;
    --selection: rgba(9, 105, 218, 0.16);
    --kw: #cf222e;
    --str: #0a3069;
    --cmt: #6e7781;
    --num: #0550ae;
    color-scheme: light;
  }

  * {
    box-sizing: border-box;
  }

  ::selection {
    background: var(--selection);
  }

  html, body {
    margin: 0;
    padding: 0;
    width: 100%;
    height: 100%;
    background: var(--bg);
    color: var(--fg);
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Hiragino Sans GB", "SF Pro Text", sans-serif;
    font-size: 15.5px;
    line-height: 1.74;
    -webkit-font-smoothing: antialiased;
    overflow: hidden;
    transition: background-color 0.16s ease, color 0.16s ease;
  }

  ::-webkit-scrollbar {
    width: 7px;
    height: 7px;
  }
  ::-webkit-scrollbar-track {
    background: transparent;
  }
  ::-webkit-scrollbar-thumb {
    background: rgba(128, 128, 128, 0.22);
    border-radius: 4px;
  }
  ::-webkit-scrollbar-thumb:hover {
    background: rgba(128, 128, 128, 0.38);
  }

  .pane-scroll {
    width: 100%;
    height: 100%;
    overflow-y: auto;
    overflow-x: hidden;
  }

  .hidden {
    display: none !important;
  }

  /* Centered Zen Typography for Pure Read & Typora-style Live WYSIWYG */
  .md-prose {
    max-width: 720px;
    margin: 0 auto;
    padding: 20px 42px 96px 42px;
    word-wrap: break-word;
  }

  #wysiwyg-editor {
    min-height: calc(100vh - 36px);
    outline: none;
    cursor: text;
  }

  #wysiwyg-editor[data-empty="true"] > p:first-child::before {
    content: "输入 Markdown 即时渲染（如 # 标题、**粗体**、- 列表、```代码块）…";
    color: var(--subtle);
    pointer-events: none;
    float: left;
    height: 0;
  }

  /* Headings */
  .md-prose h1, .md-prose h2, .md-prose h3,
  .md-prose h4, .md-prose h5, .md-prose h6 {
    color: var(--fg);
    font-weight: 650;
    line-height: 1.35;
    margin-top: 1.55em;
    margin-bottom: 0.6em;
    letter-spacing: -0.01em;
  }
  .md-prose > :first-child {
    margin-top: 0.2em !important;
  }
  .md-prose h1 {
    font-size: 1.9em;
    padding-bottom: 0.24em;
    border-bottom: 1px solid var(--border);
  }
  .md-prose h2 {
    font-size: 1.45em;
    padding-bottom: 0.18em;
    border-bottom: 1px solid var(--border);
  }
  .md-prose h3 { font-size: 1.2em; }
  .md-prose h4 { font-size: 1.05em; }
  .md-prose h5 { font-size: 0.95em; color: var(--muted); }
  .md-prose h6 { font-size: 0.9em; color: var(--muted); }

  .md-prose p {
    margin: 0.72em 0;
    min-height: 1.74em;
  }

  .md-prose a {
    color: var(--accent);
    text-decoration: none;
  }
  .md-prose a:hover {
    text-decoration: underline;
  }

  .md-prose strong {
    font-weight: 650;
  }

  .md-prose blockquote {
    margin: 1em 0;
    padding: 0.2em 1em;
    color: var(--muted);
    border-left: 3px solid var(--quote-border);
  }
  .md-prose blockquote p {
    margin: 0.35em 0;
  }

  .md-prose ul, .md-prose ol {
    margin: 0.75em 0;
    padding-left: 1.65em;
  }
  .md-prose li {
    margin: 0.28em 0;
  }
  .md-prose li.task-list-item {
    list-style: none;
    margin-left: -1.35em;
    display: flex;
    align-items: baseline;
    gap: 0.5em;
  }
  .md-prose li.task-list-item input[type="checkbox"] {
    accent-color: var(--accent);
    transform: translateY(1.5px);
    margin: 0;
    cursor: pointer;
  }
  .md-prose li.task-list-item > span {
    flex: 1;
    min-width: 1px;
    outline: none;
  }
  #read-scroll li.task-list-item input[type="checkbox"] {
    pointer-events: none;
  }

  .md-prose code {
    font-family: "SF Mono", ui-monospace, Menlo, Monaco, monospace;
    font-size: 0.87em;
    background: var(--code-bg);
    border: 1px solid var(--border);
    padding: 0.14em 0.42em;
    border-radius: 5px;
  }

  .md-prose pre {
    position: relative;
    margin: 1.1em 0;
    padding: 14px 16px;
    background: var(--code-bg);
    border: 1px solid var(--border);
    border-radius: 8px;
    overflow-x: auto;
    line-height: 1.55;
  }
  .md-prose pre code {
    background: transparent;
    border: none;
    padding: 0;
    font-size: 13.5px;
    color: var(--fg);
    white-space: pre;
    display: block;
    min-height: 1.55em;
    outline: none;
  }
  .md-prose pre[data-lang]:not([data-lang=""])::after {
    content: attr(data-lang);
    position: absolute;
    top: 6px;
    right: 10px;
    font-family: "SF Mono", ui-monospace, monospace;
    font-size: 11px;
    color: var(--subtle);
    text-transform: lowercase;
    pointer-events: none;
  }
  #wysiwyg-editor pre:focus-within {
    border-color: var(--accent);
  }
  #wysiwyg-editor pre:focus-within::before {
    content: "⌘↵ 跳出代码块";
    position: absolute;
    bottom: 5px;
    right: 10px;
    font-size: 10.5px;
    color: var(--subtle);
    pointer-events: none;
  }

  .tok-kw { color: var(--kw); }
  .tok-str { color: var(--str); }
  .tok-cmt { color: var(--cmt); font-style: italic; }
  .tok-num { color: var(--num); }

  .md-prose hr {
    border: none;
    border-top: 1px solid var(--border);
    margin: 1.8em 0;
  }

  .md-prose table {
    width: 100%;
    border-collapse: collapse;
    margin: 1.1em 0;
    font-size: 14px;
  }
  .md-prose th, .md-prose td {
    border: 1px solid var(--border);
    padding: 8px 12px;
    text-align: left;
    min-width: 48px;
  }
  .md-prose th {
    background: var(--code-bg);
    font-weight: 600;
  }
  .md-prose tr:nth-child(even) td {
    background: var(--table-alt);
  }

  .md-prose img {
    max-width: 100%;
    border-radius: 6px;
    height: auto;
  }

  /* Mode 3: Split Source + Live Preview */
  #split-container {
    display: grid;
    grid-template-columns: 1fr 1fr;
    width: 100%;
    height: 100%;
  }

  #source-pane {
    height: 100%;
    border-right: 1px solid var(--border);
    display: flex;
    flex-direction: column;
  }

  #source-textarea {
    width: 100%;
    height: 100%;
    resize: none;
    border: none;
    outline: none;
    background: var(--bg);
    color: var(--fg);
    font-family: "SF Mono", ui-monospace, Menlo, Monaco, monospace;
    font-size: 13.8px;
    line-height: 1.68;
    padding: 22px 26px 72px 28px;
    tab-size: 2;
  }

  #split-preview-scroll .md-prose {
    max-width: none;
    padding: 20px 30px 72px 30px;
  }
</style>
</head>
<body>
  <!-- 1. Pure Read View (Default when opening existing files) -->
  <div id="read-scroll" class="pane-scroll">
    <article id="read-article" class="md-prose"></article>
  </div>

  <!-- 2. Typora-style Instant Live Preview WYSIWYG Editor -->
  <div id="wysiwyg-scroll" class="pane-scroll hidden">
    <article id="wysiwyg-editor" class="md-prose" contenteditable="true" spellcheck="false"></article>
  </div>

  <!-- 3. Split Source + Preview View -->
  <div id="split-container" class="hidden">
    <div id="source-pane">
      <textarea id="source-textarea" spellcheck="false" placeholder="输入 Markdown 源码…"></textarea>
    </div>
    <div id="split-preview-scroll" class="pane-scroll">
      <article id="split-preview" class="md-prose"></article>
    </div>
  </div>

<script>
(function() {
  try {
    document.execCommand("defaultParagraphSeparator", false, "p");
  } catch (_) {}

  let currentMarkdown = "";
  let currentMode = "\#(initialMode.rawValue)";
  let baseDirHref = "";
  let isApplyingExternal = false;
  let imeComposing = false;
  let wysiwygDebounce = null;

  const readScroll = document.getElementById("read-scroll");
  const readArticle = document.getElementById("read-article");
  const wysiwygScroll = document.getElementById("wysiwyg-scroll");
  const wysiwygEditor = document.getElementById("wysiwyg-editor");
  const splitContainer = document.getElementById("split-container");
  const sourceTextarea = document.getElementById("source-textarea");
  const splitPreviewScroll = document.getElementById("split-preview-scroll");
  const splitPreview = document.getElementById("split-preview");

  function postToSwift(payload) {
    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.mdeBridge) {
      window.webkit.messageHandlers.mdeBridge.postMessage(payload);
    }
  }

  function escapeHTML(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function resolveUrl(src) {
    if (!src) return "";
    if (/^(https?:|data:|mailto:|file:|#)/i.test(src)) return src;
    if (baseDirHref) {
      const clean = src.replace(/^\.\//, "");
      return baseDirHref + clean;
    }
    return src;
  }

  function highlightCode(raw, lang) {
    let html = escapeHTML(raw);
    if (!lang) return html;
    const tokenRegex = /(\/\/[^\n]*|#[^\n]*)|("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|\b(func|let|var|struct|class|enum|import|return|if|else|for|while|switch|case|guard|public|private|async|await|try|catch|const|function|export|default|from|def|None|True|False|true|false|null)\b|\b(\d+(?:\.\d+)?)\b/g;
    return html.replace(tokenRegex, function(match, cmt, str, kw, num) {
      if (cmt) return '<span class="tok-cmt">' + cmt + '</span>';
      if (str) return '<span class="tok-str">' + str + '</span>';
      if (kw)  return '<span class="tok-kw">' + kw + '</span>';
      if (num) return '<span class="tok-num">' + num + '</span>';
      return match;
    });
  }

  // Inline GFM Parser
  function parseInline(text) {
    const codeSlots = [];
    let working = escapeHTML(text);

    working = working.replace(/`([^`\n]+)`/g, function(_, codeContent) {
      const idx = codeSlots.length;
      codeSlots.push("<code>" + codeContent + "</code>");
      return "\u0000CODE" + idx + "\u0000";
    });

    working = working.replace(/!\[([^\]]*)\]\(([^)\s]+)(?:\s+&quot;([^&]*)&quot;)?\)/g, function(_, alt, rawSrc) {
      const resolved = resolveUrl(rawSrc);
      return '<img src="' + resolved + '" data-raw-src="' + rawSrc + '" alt="' + alt + '" />';
    });

    working = working.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, function(_, label, href) {
      return '<a href="' + href + '" data-raw-href="' + href + '">' + label + '</a>';
    });

    working = working.replace(/\*\*\*([^*]+)\*\*\*/g, "<strong><em>$1</em></strong>");
    working = working.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
    working = working.replace(/__([^_]+)__/g, "<strong>$1</strong>");
    working = working.replace(/(^|[^*])\*([^*\n]+)\*/g, "$1<em>$2</em>");
    working = working.replace(/(^|[\s(])_([^_\n]+)_(?=[\s).,!?:;]|$)/g, "$1<em>$2</em>");
    working = working.replace(/~~([^~]+)~~/g, "<del>$1</del>");

    working = working.replace(/\u0000CODE(\d+)\u0000/g, function(_, idx) {
      return codeSlots[Number(idx)] || "";
    });

    return working;
  }

  function splitTableRow(line) {
    let s = line.trim();
    if (s.startsWith("|")) s = s.slice(1);
    if (s.endsWith("|")) s = s.slice(0, -1);
    return s.split("|").map(c => c.trim());
  }

  function isTableDivider(line) {
    if (!line || !line.includes("-")) return false;
    const cells = splitTableRow(line);
    return cells.length > 0 && cells.every(c => /^:?-{2,}:?$/.test(c));
  }

  // Block GFM Parser -> HTML
  function parseMarkdown(md, withSyntaxHighlight) {
    if (!md || !md.trim()) return "";
    const lines = md.replace(/\r\n/g, "\n").split("\n");
    const out = [];
    let i = 0;
    let headingCounter = 0;

    while (i < lines.length) {
      const line = lines[i];
      const trimmed = line.trim();

      if (trimmed === "") {
        i++;
        continue;
      }

      // 1. Fenced Code Block
      const fenceMatch = trimmed.match(/^(`{3,}|~{3,})\s*([^\s`~]*)/);
      if (fenceMatch) {
        const fence = fenceMatch[1];
        const lang = fenceMatch[2] || "";
        const codeLines = [];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith(fence)) {
          codeLines.push(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        const rawCode = codeLines.join("\n");
        const renderedCode = withSyntaxHighlight ? highlightCode(rawCode, lang) : escapeHTML(rawCode || "\n");
        out.push('<pre data-lang="' + escapeHTML(lang) + '"><code>' + renderedCode + '</code></pre>');
        continue;
      }

      // 2. ATX Heading
      const hMatch = trimmed.match(/^(#{1,6})\s+(.+?)\s*#*\s*$/);
      if (hMatch) {
        const level = hMatch[1].length;
        const hIdx = headingCounter++;
        out.push('<h' + level + ' data-heading-idx="' + hIdx + '">' + parseInline(hMatch[2]) + '</h' + level + '>');
        i++;
        continue;
      }

      // 3. Horizontal Rule
      if (/^(?:-\s*){3,}$|^(?:\*\s*){3,}$|^(?:_\s*){3,}$/.test(trimmed)) {
        out.push("<hr />");
        i++;
        continue;
      }

      // 4. GFM Table
      if (line.includes("|") && i + 1 < lines.length && isTableDivider(lines[i + 1])) {
        const headers = splitTableRow(line);
        const aligns = splitTableRow(lines[i + 1]).map(c => {
          if (c.startsWith(":") && c.endsWith(":")) return "center";
          if (c.endsWith(":")) return "right";
          return "left";
        });
        i += 2;
        let tbl = "<table><thead><tr>";
        headers.forEach((h, idx) => {
          const al = aligns[idx] || "left";
          tbl += '<th style="text-align:' + al + '" data-align="' + al + '">' + parseInline(h) + "</th>";
        });
        tbl += "</tr></thead><tbody>";
        while (i < lines.length && lines[i].trim() !== "" && lines[i].includes("|")) {
          const rowCells = splitTableRow(lines[i]);
          tbl += "<tr>";
          headers.forEach((_, idx) => {
            const al = aligns[idx] || "left";
            tbl += '<td style="text-align:' + al + '">' + parseInline(rowCells[idx] || "") + "</td>";
          });
          tbl += "</tr>";
          i++;
        }
        tbl += "</tbody></table>";
        out.push(tbl);
        continue;
      }

      // 5. Blockquote
      if (/^>\s?/.test(trimmed)) {
        const qLines = [];
        while (i < lines.length && /^>\s?/.test(lines[i].trim())) {
          qLines.push(lines[i].trim().replace(/^>\s?/, ""));
          i++;
        }
        out.push("<blockquote>" + (parseMarkdown(qLines.join("\n"), withSyntaxHighlight) || "<p><br></p>") + "</blockquote>");
        continue;
      }

      // 6. Unordered / Task List
      if (/^[-*+]\s+/.test(trimmed)) {
        let ul = "<ul>";
        while (i < lines.length && /^\s*[-*+]\s+/.test(lines[i])) {
          const itemText = lines[i].replace(/^\s*[-*+]\s+/, "");
          const taskMatch = itemText.match(/^\[([ xX])\]\s+(.*)$/);
          if (taskMatch) {
            const checked = taskMatch[1].toLowerCase() === "x";
            ul += '<li class="task-list-item" data-task="true"><input type="checkbox"' + (checked ? " checked" : "") + ' /><span>' + parseInline(taskMatch[2]) + "</span></li>";
          } else {
            ul += "<li>" + parseInline(itemText) + "</li>";
          }
          i++;
        }
        ul += "</ul>";
        out.push(ul);
        continue;
      }

      // 7. Ordered List
      if (/^\d+\.\s+/.test(trimmed)) {
        let ol = "<ol>";
        while (i < lines.length && /^\s*\d+\.\s+/.test(lines[i])) {
          const itemText = lines[i].replace(/^\s*\d+\.\s+/, "");
          ol += "<li>" + parseInline(itemText) + "</li>";
          i++;
        }
        ol += "</ol>";
        out.push(ol);
        continue;
      }

      // 8. Paragraph
      const pLines = [];
      while (
        i < lines.length &&
        lines[i].trim() !== "" &&
        !/^(#{1,6}\s|`{3,}|~{3,}|>\s?|[-*+]\s+|\d+\.\s+)/.test(lines[i].trim()) &&
        !/^(?:-\s*){3,}$|^(?:\*\s*){3,}$|^(?:_\s*){3,}$/.test(lines[i].trim()) &&
        !(lines[i].includes("|") && i + 1 < lines.length && isTableDivider(lines[i + 1]))
      ) {
        pLines.push(lines[i]);
        i++;
      }
      if (pLines.length > 0) {
        out.push("<p>" + pLines.map(l => parseInline(l)).join("<br />") + "</p>");
      } else {
        i++;
      }
    }

    return out.join("\n");
  }

  // Serializer: WYSIWYG DOM -> Clean GFM Markdown
  function serializeInline(node) {
    if (node.nodeType === Node.TEXT_NODE) {
      return node.nodeValue.replace(/\u00A0/g, " ").replace(/\u200B/g, "");
    }
    if (node.nodeType !== Node.ELEMENT_NODE) return "";
    const tag = node.tagName.toUpperCase();
    if (tag === "BR") return "\n";
    if (tag === "INPUT") return "";

    if (tag === "CODE") {
      return "`" + node.textContent.replace(/\u200B/g, "") + "`";
    }
    if (tag === "IMG") {
      const alt = node.getAttribute("alt") || "";
      const src = node.getAttribute("data-raw-src") || node.getAttribute("src") || "";
      return "![" + alt + "](" + src + ")";
    }
    if (tag === "A") {
      const href = node.getAttribute("data-raw-href") || node.getAttribute("href") || "";
      const inner = serializeInlineChildren(node);
      return "[" + inner + "](" + href + ")";
    }

    const inner = serializeInlineChildren(node);
    if (!inner) return "";
    if (tag === "STRONG" || tag === "B") return "**" + inner + "**";
    if (tag === "EM" || tag === "I") return "*" + inner + "*";
    if (tag === "DEL" || tag === "S" || tag === "STRIKE") return "~~" + inner + "~~";
    return inner;
  }

  function serializeInlineChildren(el) {
    let res = "";
    el.childNodes.forEach(ch => {
      res += serializeInline(ch);
    });
    return res;
  }

  function serializeBlockNode(node) {
    if (node.nodeType === Node.TEXT_NODE) {
      const t = node.nodeValue.replace(/\u00A0/g, " ").replace(/\u200B/g, "").trim();
      return t ? t : null;
    }
    if (node.nodeType !== Node.ELEMENT_NODE) return null;

    const tag = node.tagName.toUpperCase();

    if (/^H[1-6]$/.test(tag)) {
      const lvl = Number(tag.charAt(1));
      const txt = serializeInlineChildren(node).replace(/\n+/g, " ").trim();
      return "#".repeat(lvl) + " " + txt;
    }

    if (tag === "HR") {
      return "---";
    }

    if (tag === "PRE") {
      const lang = node.getAttribute("data-lang") || "";
      const codeEl = node.querySelector("code") || node;
      const raw = codeEl.innerText.replace(/\r\n/g, "\n").replace(/\u200B/g, "").replace(/\n$/, "");
      return "```" + lang + "\n" + raw + "\n```";
    }

    if (tag === "BLOCKQUOTE") {
      const inner = serializeBlocks(node);
      return inner
        .split("\n")
        .map(l => (l.length ? "> " + l : ">"))
        .join("\n");
    }

    if (tag === "UL") {
      const items = [];
      Array.from(node.children).forEach(li => {
        if (li.tagName && li.tagName.toUpperCase() === "LI") {
          const cb = li.querySelector('input[type="checkbox"]');
          if (cb || li.getAttribute("data-task") === "true") {
            const mark = (cb && cb.checked) ? "[x] " : "[ ] ";
            const span = li.querySelector("span");
            const txt = span ? serializeInlineChildren(span).trim() : serializeInlineChildren(li).trim();
            items.push("- " + mark + txt);
          } else {
            items.push("- " + serializeInlineChildren(li).trim());
          }
        }
      });
      return items.join("\n");
    }

    if (tag === "OL") {
      const items = [];
      let num = 1;
      Array.from(node.children).forEach(li => {
        if (li.tagName && li.tagName.toUpperCase() === "LI") {
          items.push(num + ". " + serializeInlineChildren(li).trim());
          num++;
        }
      });
      return items.join("\n");
    }

    if (tag === "TABLE") {
      const rows = Array.from(node.querySelectorAll("tr"));
      if (rows.length === 0) return "";
      const headerCells = Array.from(rows[0].querySelectorAll("th, td"));
      const headers = headerCells.map(c => serializeInlineChildren(c).replace(/\n/g, " ").trim());
      const dividers = headerCells.map(c => {
        const al = c.getAttribute("data-align") || c.style.textAlign || "left";
        if (al === "center") return ":---:";
        if (al === "right") return "---:";
        return ":---";
      });
      const tableLines = [
        "| " + headers.join(" | ") + " |",
        "| " + dividers.join(" | ") + " |"
      ];
      for (let r = 1; r < rows.length; r++) {
        const cells = Array.from(rows[r].querySelectorAll("td, th")).map(c =>
          serializeInlineChildren(c).replace(/\n/g, " ").trim()
        );
        tableLines.push("| " + cells.join(" | ") + " |");
      }
      return tableLines.join("\n");
    }

    if (tag === "P" || tag === "DIV") {
      const hasBlockChild = Array.from(node.children).some(c =>
        /^(P|DIV|H[1-6]|UL|OL|PRE|BLOCKQUOTE|TABLE|HR)$/.test(c.tagName)
      );
      if (hasBlockChild) {
        return serializeBlocks(node);
      }
      const content = serializeInlineChildren(node).trim();
      return content.length > 0 ? content : null;
    }

    const fallback = serializeInlineChildren(node).trim();
    return fallback.length > 0 ? fallback : null;
  }

  function serializeBlocks(container) {
    const blocks = [];
    container.childNodes.forEach(node => {
      const serialized = serializeBlockNode(node);
      if (serialized !== null && serialized !== "") {
        blocks.push(serialized);
      }
    });
    return blocks.join("\n\n");
  }

  // Ensure empty WYSIWYG editor always contains a real <p><br></p> block on line 1
  // so Typora-style live Markdown triggers work immediately in brand-new documents!
  function ensureWysiwygRootBlock() {
    if (!wysiwygEditor.firstChild) {
      const p = document.createElement("p");
      p.innerHTML = "<br>";
      wysiwygEditor.appendChild(p);
    } else if (
      wysiwygEditor.childNodes.length === 1 &&
      wysiwygEditor.firstChild.nodeType === Node.TEXT_NODE
    ) {
      const txt = wysiwygEditor.firstChild.nodeValue;
      const p = document.createElement("p");
      p.textContent = txt;
      wysiwygEditor.innerHTML = "";
      wysiwygEditor.appendChild(p);
      placeCaretAtEnd(p);
    }
    // Always keep an accessible trailing paragraph after terminal <pre> or <table>
    const last = wysiwygEditor.lastElementChild;
    if (last && (last.tagName === "PRE" || last.tagName === "TABLE" || last.tagName === "HR")) {
      const tail = document.createElement("p");
      tail.innerHTML = "<br>";
      wysiwygEditor.appendChild(tail);
    }
    updateEmptyPlaceholderState();
  }

  function updateEmptyPlaceholderState() {
    const isEmpty = !currentMarkdown || currentMarkdown.trim().length === 0;
    if (isEmpty && wysiwygEditor.children.length <= 1 && wysiwygEditor.textContent.replace(/\u200B/g, "").trim() === "") {
      wysiwygEditor.setAttribute("data-empty", "true");
    } else {
      wysiwygEditor.removeAttribute("data-empty");
    }
  }

  function renderWysiwygFromMarkdown() {
    const parsed = parseMarkdown(currentMarkdown, false);
    wysiwygEditor.innerHTML = parsed || "<p><br></p>";
    ensureWysiwygRootBlock();
  }

  function renderAllViewsFromMarkdown() {
    readArticle.innerHTML = parseMarkdown(currentMarkdown, true);
    renderWysiwygFromMarkdown();
    sourceTextarea.value = currentMarkdown;
    splitPreview.innerHTML = parseMarkdown(currentMarkdown, true);
  }

  function syncModeVisibility() {
    readScroll.classList.toggle("hidden", currentMode !== "read");
    wysiwygScroll.classList.toggle("hidden", currentMode !== "wysiwyg");
    splitContainer.classList.toggle("hidden", currentMode !== "split");

    if (currentMode === "read") {
      readArticle.innerHTML = parseMarkdown(currentMarkdown, true);
    } else if (currentMode === "wysiwyg") {
      renderWysiwygFromMarkdown();
    } else if (currentMode === "split") {
      if (sourceTextarea.value !== currentMarkdown) {
        sourceTextarea.value = currentMarkdown;
      }
      splitPreview.innerHTML = parseMarkdown(currentMarkdown, true);
    }
  }

  function placeCaret(node, offset) {
    const range = document.createRange();
    const sel = window.getSelection();
    range.setStart(node, offset);
    range.collapse(true);
    sel.removeAllRanges();
    sel.addRange(range);
  }

  function placeCaretAtStart(el) {
    const range = document.createRange();
    const sel = window.getSelection();
    range.selectNodeContents(el);
    range.collapse(true);
    sel.removeAllRanges();
    sel.addRange(range);
  }

  function placeCaretAtEnd(el) {
    const range = document.createRange();
    const sel = window.getSelection();
    range.selectNodeContents(el);
    range.collapse(false);
    sel.removeAllRanges();
    sel.addRange(range);
  }

  // Normalize bare text node directly under #wysiwyg-editor into a <p> and return current block
  function getActiveEditableBlock() {
    const sel = window.getSelection();
    if (!sel || !sel.isCollapsed || !sel.anchorNode) return null;
    let anchor = sel.anchorNode;
    let offset = sel.anchorOffset;

    if (anchor === wysiwygEditor) {
      ensureWysiwygRootBlock();
      const firstP = wysiwygEditor.querySelector("p");
      if (firstP) placeCaretAtStart(firstP);
      return null;
    }

    if (anchor.nodeType === Node.TEXT_NODE && anchor.parentElement === wysiwygEditor) {
      const p = document.createElement("p");
      anchor.replaceWith(p);
      p.appendChild(anchor);
      placeCaret(anchor, offset);
    }

    const el = anchor.nodeType === Node.ELEMENT_NODE ? anchor : anchor.parentElement;
    if (!el || !wysiwygEditor.contains(el)) return null;
    if (el.closest("pre, table, code")) return null;
    return el.closest("p, div, h1, h2, h3, h4, h5, h6");
  }

  function createTaskListItem(text, checked) {
    const li = document.createElement("li");
    li.className = "task-list-item";
    li.setAttribute("data-task", "true");
    const cb = document.createElement("input");
    cb.type = "checkbox";
    cb.checked = !!checked;
    const sp = document.createElement("span");
    if (text) {
      sp.textContent = text;
    } else {
      sp.innerHTML = "<br>";
    }
    li.appendChild(cb);
    li.appendChild(sp);
    return { li, sp };
  }

  // 1. Typora-style Block-Level Live Triggers on Space / Enter
  function tryApplyBlockPrefixOnKeydown(e) {
    const sel = window.getSelection();
    if (!sel || !sel.isCollapsed || !sel.anchorNode) return false;

    const block = getActiveEditableBlock();
    if (!block) return false;

    const anchor = sel.anchorNode;
    if (anchor.nodeType !== Node.TEXT_NODE) return false;
    // Ensure anchor is at the start of the block (no preceding sibling elements with text)
    if (anchor !== block.firstChild) {
      let prev = anchor.previousSibling;
      while (prev) {
        if (prev.textContent && prev.textContent.replace(/\u200B/g, "").length > 0) return false;
        prev = prev.previousSibling;
      }
    }

    const textBefore = anchor.nodeValue.slice(0, sel.anchorOffset).replace(/\u200B/g, "");
    const restText = anchor.nodeValue.slice(sel.anchorOffset);

    if (e.key === " ") {
      // Heading: # .. ###### + Space
      const hMatch = textBefore.match(/^(#{1,6})$/);
      if (hMatch) {
        e.preventDefault();
        const h = document.createElement("h" + hMatch[1].length);
        anchor.nodeValue = restText;
        while (block.firstChild) h.appendChild(block.firstChild);
        if (!h.textContent.trim()) h.innerHTML = "<br>";
        block.replaceWith(h);
        placeCaretAtStart(h);
        scheduleWysiwygSync();
        return true;
      }

      // Blockquote: > + Space
      if (textBefore === ">") {
        e.preventDefault();
        const bq = document.createElement("blockquote");
        const p = document.createElement("p");
        anchor.nodeValue = restText;
        while (block.firstChild) p.appendChild(block.firstChild);
        if (!p.textContent.trim()) p.innerHTML = "<br>";
        bq.appendChild(p);
        block.replaceWith(bq);
        placeCaretAtStart(p);
        scheduleWysiwygSync();
        return true;
      }

      // Task List: - [ ] / [ ] / [] / - [x] + Space
      const taskPrefix = textBefore.match(/^(?:[-*+]\s+)?\[([ xX]?)\]$/);
      if (taskPrefix) {
        e.preventDefault();
        const ul = document.createElement("ul");
        const checked = taskPrefix[1].toLowerCase() === "x";
        const { li, sp } = createTaskListItem(restText.trim(), checked);
        ul.appendChild(li);
        block.replaceWith(ul);
        placeCaretAtStart(sp);
        scheduleWysiwygSync();
        return true;
      }

      // Unordered List: - / * / + + Space
      if (textBefore === "-" || textBefore === "*" || textBefore === "+") {
        e.preventDefault();
        const ul = document.createElement("ul");
        const li = document.createElement("li");
        anchor.nodeValue = restText;
        while (block.firstChild) li.appendChild(block.firstChild);
        if (!li.textContent.trim()) li.innerHTML = "<br>";
        ul.appendChild(li);
        block.replaceWith(ul);
        placeCaretAtStart(li);
        scheduleWysiwygSync();
        return true;
      }

      // Ordered List: 1. + Space
      const olMatch = textBefore.match(/^(\d+)\.$/);
      if (olMatch) {
        e.preventDefault();
        const ol = document.createElement("ol");
        if (olMatch[1] !== "1") ol.setAttribute("start", olMatch[1]);
        const li = document.createElement("li");
        anchor.nodeValue = restText;
        while (block.firstChild) li.appendChild(block.firstChild);
        if (!li.textContent.trim()) li.innerHTML = "<br>";
        ol.appendChild(li);
        block.replaceWith(ol);
        placeCaretAtStart(li);
        scheduleWysiwygSync();
        return true;
      }
    }

    if (e.key === "Enter") {
      const fullLine = block.textContent.replace(/\u200B/g, "").trim();

      // Fenced Code Block: ```lang + Enter
      const fence = fullLine.match(/^(?:```|~~~)\s*([a-zA-Z0-9_+-]*)$/);
      if (fence) {
        e.preventDefault();
        const pre = document.createElement("pre");
        pre.setAttribute("data-lang", fence[1] || "");
        const code = document.createElement("code");
        code.textContent = "\n";
        pre.appendChild(code);
        block.replaceWith(pre);
        ensureWysiwygRootBlock();
        placeCaret(code.firstChild, 0);
        scheduleWysiwygSync();
        return true;
      }

      // Horizontal Rule: --- / *** / ___ + Enter
      if (/^(?:---|___|\*\*\*)$/.test(fullLine)) {
        e.preventDefault();
        const hr = document.createElement("hr");
        const p = document.createElement("p");
        p.innerHTML = "<br>";
        block.replaceWith(hr);
        hr.insertAdjacentElement("afterend", p);
        placeCaretAtStart(p);
        scheduleWysiwygSync();
        return true;
      }

      // Quick GFM Table: | 列1 | 列2 | + Enter
      if (/^\|.+\|$/.test(fullLine)) {
        const cols = splitTableRow(fullLine).filter((c, i, arr) => !(arr.length === 1 && c === ""));
        if (cols.length >= 1) {
          e.preventDefault();
          const table = document.createElement("table");
          const thead = document.createElement("thead");
          const trHead = document.createElement("tr");
          cols.forEach(colName => {
            const th = document.createElement("th");
            th.setAttribute("data-align", "left");
            th.style.textAlign = "left";
            th.innerHTML = parseInline(colName) || "列";
            trHead.appendChild(th);
          });
          thead.appendChild(trHead);
          const tbody = document.createElement("tbody");
          const trBody = document.createElement("tr");
          let firstTd = null;
          cols.forEach((_, idx) => {
            const td = document.createElement("td");
            td.style.textAlign = "left";
            td.innerHTML = "<br>";
            if (idx === 0) firstTd = td;
            trBody.appendChild(td);
          });
          tbody.appendChild(trBody);
          table.appendChild(thead);
          table.appendChild(tbody);
          block.replaceWith(table);
          ensureWysiwygRootBlock();
          if (firstTd) placeCaretAtStart(firstTd);
          scheduleWysiwygSync();
          return true;
        }
      }
    }

    return false;
  }

  // Fallback block check on input (e.g. after Chinese IME space or full-line typing)
  function tryApplyBlockPatternOnInput() {
    const block = getActiveEditableBlock();
    if (!block || !/^(P|DIV)$/.test(block.tagName)) return false;
    const raw = block.textContent.replace(/\u200B/g, "").replace(/\u00A0/g, " ");
    const hMatch = raw.match(/^(#{1,6})\s+(.+)$/);
    if (hMatch) {
      const h = document.createElement("h" + hMatch[1].length);
      h.textContent = hMatch[2];
      block.replaceWith(h);
      placeCaretAtEnd(h);
      return true;
    }
    return false;
  }

  // 2. Typora-style Inline Live Markdown Conversion (**bold**, *italic*, `code`, ~~del~~, [link](url), ![img](url))
  function tryApplyInlineMarkdown() {
    const sel = window.getSelection();
    if (!sel || !sel.isCollapsed || !sel.anchorNode) return false;
    const node = sel.anchorNode;
    if (node.nodeType !== Node.TEXT_NODE) return false;
    const parent = node.parentElement;
    if (!parent || !wysiwygEditor.contains(parent)) return false;
    if (parent.closest("pre, code")) return false;

    const offset = sel.anchorOffset;
    const before = node.nodeValue.slice(0, offset);
    const after = node.nodeValue.slice(offset);

    const rules = [
      // Inline code: `code`
      {
        regex: /`([^`\n]+)`$/,
        build: (m) => {
          const el = document.createElement("code");
          el.textContent = m[1];
          return { el, prefixKeep: "" };
        }
      },
      // Image: ![alt](url)
      {
        regex: /!\[([^\]]*)\]\(([^)\s]+)\)$/,
        build: (m) => {
          const el = document.createElement("img");
          el.setAttribute("alt", m[1]);
          el.setAttribute("data-raw-src", m[2]);
          el.setAttribute("src", resolveUrl(m[2]));
          return { el, prefixKeep: "" };
        }
      },
      // Link: [label](url)
      {
        regex: /(^|[^!])\[([^\]]+)\]\(([^)\s]+)\)$/,
        build: (m) => {
          const el = document.createElement("a");
          el.setAttribute("href", m[3]);
          el.setAttribute("data-raw-href", m[3]);
          el.textContent = m[2];
          return { el, prefixKeep: m[1] || "" };
        }
      },
      // Bold + Italic: ***text***
      {
        regex: /\*\*\*([^*\n]+)\*\*\*$/,
        build: (m) => {
          const strong = document.createElement("strong");
          const em = document.createElement("em");
          em.textContent = m[1];
          strong.appendChild(em);
          return { el: strong, prefixKeep: "" };
        }
      },
      // Bold: **text** (guarded so ***text** doesn't fire early)
      {
        regex: /(^|[^*])\*\*([^*\n]+)\*\*$/,
        build: (m) => {
          const el = document.createElement("strong");
          el.textContent = m[2];
          return { el, prefixKeep: m[1] || "" };
        }
      },
      // Bold: __text__
      {
        regex: /(^|[^_])__([^_\n]+)__$/,
        build: (m) => {
          const el = document.createElement("strong");
          el.textContent = m[2];
          return { el, prefixKeep: m[1] || "" };
        }
      },
      // Strikethrough: ~~text~~
      {
        regex: /~~([^~\n]+)~~$/,
        build: (m) => {
          const el = document.createElement("del");
          el.textContent = m[1];
          return { el, prefixKeep: "" };
        }
      },
      // Italic: *text* (guarded so **text* doesn't fire early!)
      {
        regex: /(^|[^*])\*([^*\n]+)\*$/,
        build: (m) => {
          const el = document.createElement("em");
          el.textContent = m[2];
          return { el, prefixKeep: m[1] || "" };
        }
      }
    ];

    for (const rule of rules) {
      const match = before.match(rule.regex);
      if (match) {
        const { el, prefixKeep } = rule.build(match);
        const startIdx = before.length - match[0].length + prefixKeep.length;
        const headText = before.slice(0, startIdx);

        const frag = document.createDocumentFragment();
        if (headText) {
          frag.appendChild(document.createTextNode(headText));
        }
        frag.appendChild(el);

        // Place a zero-width space outside the formatted inline tag so subsequent typing isn't trapped inside it
        const tailStr = "\u200B" + after;
        const tailNode = document.createTextNode(tailStr);
        frag.appendChild(tailNode);

        node.replaceWith(frag);
        placeCaret(tailNode, 1);
        return true;
      }
    }

    return false;
  }

  function scheduleWysiwygSync() {
    if (isApplyingExternal) return;
    updateEmptyPlaceholderState();
    if (wysiwygDebounce) clearTimeout(wysiwygDebounce);
    wysiwygDebounce = setTimeout(() => {
      currentMarkdown = serializeBlocks(wysiwygEditor).replace(/\u200B/g, "");
      updateEmptyPlaceholderState();
      postToSwift({ type: "contentChanged", markdown: currentMarkdown });
    }, 60);
  }

  // IME Composition guards (crucial for macOS Chinese Pinyin input)
  wysiwygEditor.addEventListener("compositionstart", function() {
    imeComposing = true;
  });

  wysiwygEditor.addEventListener("compositionend", function() {
    imeComposing = false;
    tryApplyBlockPatternOnInput();
    tryApplyInlineMarkdown();
    scheduleWysiwygSync();
  });

  wysiwygEditor.addEventListener("keydown", function(e) {
    if (imeComposing || e.isComposing || e.keyCode === 229) return;

    const sel = window.getSelection();
    const anchorEl = sel && sel.anchorNode
      ? (sel.anchorNode.nodeType === Node.ELEMENT_NODE ? sel.anchorNode : sel.anchorNode.parentElement)
      : null;

    // A. Inside Fenced Code Block (<pre>)
    const pre = anchorEl ? anchorEl.closest("pre") : null;
    if (pre) {
      if (e.key === "Tab") {
        e.preventDefault();
        document.execCommand("insertText", false, "  ");
        scheduleWysiwygSync();
        return;
      }
      if (e.key === "Enter") {
        e.preventDefault();
        if (e.metaKey) {
          // ⌘+Enter jumps out of code block into a clean paragraph below
          let next = pre.nextElementSibling;
          if (!next || next.tagName !== "P") {
            next = document.createElement("p");
            next.innerHTML = "<br>";
            pre.insertAdjacentElement("afterend", next);
          }
          placeCaretAtStart(next);
        } else {
          document.execCommand("insertText", false, "\n");
        }
        scheduleWysiwygSync();
        return;
      }
      return;
    }

    // B. Inside Table (<th> / <td>)
    const cell = anchorEl ? anchorEl.closest("th, td") : null;
    if (cell) {
      const table = cell.closest("table");
      if (e.key === "Tab" && table) {
        e.preventDefault();
        const cells = Array.from(table.querySelectorAll("th, td"));
        const idx = cells.indexOf(cell);
        if (!e.shiftKey && idx === cells.length - 1) {
          // Append a new row automatically at end of table
          const colCount = table.querySelectorAll("thead th, tr:first-child th, tr:first-child td").length;
          const tbody = table.querySelector("tbody") || table;
          const tr = document.createElement("tr");
          let firstNew = null;
          for (let c = 0; c < colCount; c++) {
            const td = document.createElement("td");
            td.innerHTML = "<br>";
            if (c === 0) firstNew = td;
            tr.appendChild(td);
          }
          tbody.appendChild(tr);
          if (firstNew) placeCaretAtStart(firstNew);
        } else {
          const nextIdx = e.shiftKey ? Math.max(0, idx - 1) : Math.min(cells.length - 1, idx + 1);
          placeCaretAtEnd(cells[nextIdx]);
        }
        scheduleWysiwygSync();
        return;
      }
      if (e.key === "Enter" && table) {
        e.preventDefault();
        if (e.metaKey) {
          let next = table.nextElementSibling;
          if (!next || next.tagName !== "P") {
            next = document.createElement("p");
            next.innerHTML = "<br>";
            table.insertAdjacentElement("afterend", next);
          }
          placeCaretAtStart(next);
        } else {
          // Move down or insert new row
          const colCount = table.querySelectorAll("thead th").length || cell.parentElement.children.length;
          const colIdx = Array.from(cell.parentElement.children).indexOf(cell);
          const nextRow = cell.parentElement.nextElementSibling;
          if (nextRow && nextRow.children[colIdx]) {
            placeCaretAtEnd(nextRow.children[colIdx]);
          } else {
            const tbody = table.querySelector("tbody") || table;
            const tr = document.createElement("tr");
            let targetTd = null;
            for (let c = 0; c < colCount; c++) {
              const td = document.createElement("td");
              td.innerHTML = "<br>";
              if (c === colIdx) targetTd = td;
              tr.appendChild(td);
            }
            tbody.appendChild(tr);
            if (targetTd) placeCaretAtStart(targetTd);
          }
        }
        scheduleWysiwygSync();
        return;
      }
    }

    // C. Inside Task List Item (<li class="task-list-item">)
    const taskLi = anchorEl ? anchorEl.closest("li.task-list-item") : null;
    if (taskLi && e.key === "Enter") {
      e.preventDefault();
      const span = taskLi.querySelector("span");
      const txt = (span ? span.textContent : taskLi.textContent).replace(/\u200B/g, "").trim();
      if (!txt) {
        // Empty task item + Enter -> exit task list into normal paragraph
        const ul = taskLi.parentElement;
        const p = document.createElement("p");
        p.innerHTML = "<br>";
        ul.insertAdjacentElement("afterend", p);
        taskLi.remove();
        if (!ul.children.length) ul.remove();
        placeCaretAtStart(p);
      } else {
        const { li, sp } = createTaskListItem("", false);
        taskLi.insertAdjacentElement("afterend", li);
        placeCaretAtStart(sp);
      }
      scheduleWysiwygSync();
      return;
    }

    // D. Inside Heading (<h1>..<h6>): Enter creates clean <p> on next line; Backspace at start reverts to <p>
    const heading = anchorEl ? anchorEl.closest("h1, h2, h3, h4, h5, h6") : null;
    if (heading && sel && sel.isCollapsed) {
      if (e.key === "Enter") {
        e.preventDefault();
        const range = sel.getRangeAt(0);
        const tailRange = range.cloneRange();
        tailRange.selectNodeContents(heading);
        tailRange.setStart(range.endContainer, range.endOffset);
        const tailFrag = tailRange.extractContents();
        if (!heading.textContent.trim()) heading.innerHTML = "<br>";
        const p = document.createElement("p");
        p.appendChild(tailFrag);
        if (!p.textContent.trim() && !p.querySelector("br, img")) {
          p.innerHTML = "<br>";
        }
        heading.insertAdjacentElement("afterend", p);
        placeCaretAtStart(p);
        scheduleWysiwygSync();
        return;
      }
      if (e.key === "Backspace" && sel.anchorOffset === 0 && (sel.anchorNode === heading || sel.anchorNode === heading.firstChild)) {
        e.preventDefault();
        const p = document.createElement("p");
        while (heading.firstChild) p.appendChild(heading.firstChild);
        if (!p.innerHTML) p.innerHTML = "<br>";
        heading.replaceWith(p);
        placeCaretAtStart(p);
        scheduleWysiwygSync();
        return;
      }
    }

    // E. Inside Blockquote: Enter on empty paragraph exits blockquote
    const bq = anchorEl ? anchorEl.closest("blockquote") : null;
    if (bq && e.key === "Enter") {
      const pInBq = anchorEl.closest("p, div");
      if (pInBq && pInBq.textContent.replace(/\u200B/g, "").trim() === "") {
        e.preventDefault();
        const outP = document.createElement("p");
        outP.innerHTML = "<br>";
        bq.insertAdjacentElement("afterend", outP);
        pInBq.remove();
        if (!bq.textContent.trim()) bq.remove();
        placeCaretAtStart(outP);
        scheduleWysiwygSync();
        return;
      }
    }

    // F. Block Markdown prefix shortcuts (# , > , - , 1. , - [ ] , ```, ---, | table |)
    tryApplyBlockPrefixOnKeydown(e);
  });

  wysiwygEditor.addEventListener("input", function(e) {
    if (isApplyingExternal) return;
    if (imeComposing || e.isComposing) return;
    ensureWysiwygRootBlock();
    tryApplyBlockPatternOnInput();
    tryApplyInlineMarkdown();
    scheduleWysiwygSync();
  });

  // Smart Markdown Paste: pasting raw Markdown text into WYSIWYG renders blocks & inline formats immediately
  wysiwygEditor.addEventListener("paste", function(e) {
    const sel = window.getSelection();
    const anchorEl = sel && sel.anchorNode
      ? (sel.anchorNode.nodeType === Node.ELEMENT_NODE ? sel.anchorNode : sel.anchorNode.parentElement)
      : null;
    if (anchorEl && anchorEl.closest("pre, code")) return;

    const htmlData = e.clipboardData ? e.clipboardData.getData("text/html") : "";
    const plain = e.clipboardData ? e.clipboardData.getData("text/plain") : "";
    if (!plain) return;

    const looksLikeMarkdown =
      !htmlData &&
      (/(^|\n)\s*(#{1,6}\s+|```|~~~|>\s+|[-*+]\s+|\d+\.\s+|\|.+\|)/.test(plain) ||
       /(\*\*[^*]+\*\*|`[^`]+`|\[[^\]]+\]\([^)]+\)|!\[[^\]]*\]\([^)]+\))/.test(plain));

    if (looksLikeMarkdown) {
      e.preventDefault();
      const rendered = parseMarkdown(plain, false);
      if (rendered) {
        document.execCommand("insertHTML", false, rendered);
        ensureWysiwygRootBlock();
        scheduleWysiwygSync();
      }
    }
  });

  wysiwygEditor.addEventListener("change", function(e) {
    if (e.target && e.target.type === "checkbox") {
      scheduleWysiwygSync();
    }
  });

  // Source textarea events (Split mode)
  sourceTextarea.addEventListener("input", function() {
    if (isApplyingExternal) return;
    currentMarkdown = sourceTextarea.value;
    splitPreview.innerHTML = parseMarkdown(currentMarkdown, true);
    postToSwift({ type: "contentChanged", markdown: currentMarkdown });
  });

  sourceTextarea.addEventListener("keydown", function(e) {
    if (e.key === "Tab") {
      e.preventDefault();
      const start = sourceTextarea.selectionStart;
      const end = sourceTextarea.selectionEnd;
      sourceTextarea.setRangeText("  ", start, end, "end");
      sourceTextarea.dispatchEvent(new Event("input"));
    }
  });

  sourceTextarea.addEventListener("scroll", function() {
    const maxSrc = sourceTextarea.scrollHeight - sourceTextarea.clientHeight;
    if (maxSrc <= 0) return;
    const ratio = sourceTextarea.scrollTop / maxSrc;
    const maxPrev = splitPreviewScroll.scrollHeight - splitPreviewScroll.clientHeight;
    splitPreviewScroll.scrollTop = ratio * maxPrev;
  });

  document.addEventListener("click", function(e) {
    const link = e.target.closest ? e.target.closest("a") : null;
    if (!link) return;
    const href = link.getAttribute("href");
    if (!href) return;
    if (currentMode === "read" || e.metaKey || currentMode === "split") {
      e.preventDefault();
      postToSwift({ type: "openLink", url: href });
    }
  });

  function wrapSourceSelection(prefix, suffix, placeholder) {
    const start = sourceTextarea.selectionStart;
    const end = sourceTextarea.selectionEnd;
    const selected = sourceTextarea.value.slice(start, end) || placeholder;
    const replacement = prefix + selected + suffix;
    sourceTextarea.setRangeText(replacement, start, end, "select");
    sourceTextarea.focus();
    sourceTextarea.dispatchEvent(new Event("input"));
  }

  // Public API invoked by Swift
  window.MDE = {
    setDocument: function(md, baseHref) {
      isApplyingExternal = true;
      baseDirHref = baseHref || "";
      currentMarkdown = md || "";
      renderAllViewsFromMarkdown();
      readScroll.scrollTop = 0;
      wysiwygScroll.scrollTop = 0;
      sourceTextarea.scrollTop = 0;
      splitPreviewScroll.scrollTop = 0;
      isApplyingExternal = false;
      if (currentMode === "wysiwyg") {
        wysiwygEditor.focus();
        const firstP = wysiwygEditor.querySelector("p");
        if (firstP && !currentMarkdown) {
          placeCaretAtStart(firstP);
        }
      }
    },
    setTheme: function(theme) {
      document.documentElement.setAttribute("data-theme", theme);
    },
    setMode: function(mode) {
      if (currentMode === "wysiwyg" && wysiwygDebounce) {
        clearTimeout(wysiwygDebounce);
        wysiwygDebounce = null;
        currentMarkdown = serializeBlocks(wysiwygEditor).replace(/\u200B/g, "");
      }
      currentMode = mode;
      syncModeVisibility();
      if (mode === "wysiwyg") {
        wysiwygEditor.focus();
        const firstP = wysiwygEditor.querySelector("p");
        if (firstP && !currentMarkdown) {
          placeCaretAtStart(firstP);
        }
      } else if (mode === "split") {
        sourceTextarea.focus();
      }
    },
    scrollToHeading: function(idx) {
      const activeContainer =
        currentMode === "read" ? readArticle :
        currentMode === "wysiwyg" ? wysiwygEditor : splitPreview;
      const target = activeContainer.querySelector('[data-heading-idx="' + idx + '"]')
                  || activeContainer.querySelectorAll("h1, h2, h3, h4, h5, h6")[idx];
      if (target) {
        target.scrollIntoView({ behavior: "smooth", block: "start" });
      }
    },
    applyFormat: function(cmd) {
      if (currentMode === "split") {
        if (cmd === "bold") wrapSourceSelection("**", "**", "粗体文本");
        else if (cmd === "italic") wrapSourceSelection("*", "*", "斜体文本");
        else if (cmd === "inlineCode") wrapSourceSelection("`", "`", "code");
        else if (cmd === "link") wrapSourceSelection("[", "](https://)", "链接文字");
      } else if (currentMode === "wysiwyg") {
        wysiwygEditor.focus();
        if (cmd === "bold") document.execCommand("bold");
        else if (cmd === "italic") document.execCommand("italic");
        else if (cmd === "inlineCode") {
          const sel = window.getSelection();
          if (sel && sel.toString()) {
            document.execCommand("insertHTML", false, "<code>" + escapeHTML(sel.toString()) + "</code>\u200B");
          }
        } else if (cmd === "link") {
          const sel = window.getSelection();
          const txt = (sel && sel.toString()) || "链接";
          document.execCommand("insertHTML", false, '<a href="https://">' + escapeHTML(txt) + "</a>\u200B");
        }
        scheduleWysiwygSync();
      }
    }
  };

  syncModeVisibility();
  postToSwift({ type: "ready" });
})();
</script>
</body>
</html>
"""#
    }
}
