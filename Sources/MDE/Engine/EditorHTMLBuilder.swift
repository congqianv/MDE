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

  /* Centered Zen Typography for Pure Read & WYSIWYG */
  .md-prose {
    max-width: 720px;
    margin: 0 auto;
    padding: 20px 42px 88px 42px;
    word-wrap: break-word;
  }

  #wysiwyg-editor {
    min-height: calc(100vh - 36px);
    outline: none;
    cursor: text;
  }

  #wysiwyg-editor:empty::before {
    content: "开始输入 Markdown 内容…";
    color: var(--subtle);
    pointer-events: none;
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
    margin: 0.75em 0;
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
    padding: 0.25em 1em;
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
  <!-- 1. Pure Read View (Default) -->
  <div id="read-scroll" class="pane-scroll">
    <article id="read-article" class="md-prose"></article>
  </div>

  <!-- 2. Minimalist WYSIWYG Edit View -->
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
  let currentMarkdown = "";
  let currentMode = "\#(initialMode.rawValue)";
  let baseDirHref = "";
  let isApplyingExternal = false;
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
    // Lightweight single-pass tokenizer to avoid nested span corruption
    const tokenRegex = /(\/\/[^\n]*|#[^\n]*)|("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|\b(func|let|var|struct|class|enum|import|return|if|else|for|while|switch|case|guard|public|private|async|await|try|catch|const|function|export|default|from|def|None|True|False|true|false|null)\b|\b(\d+(?:\.\d+)?)\b/g;
    return html.replace(tokenRegex, function(match, cmt, str, kw, num) {
      if (cmt) return '<span class="tok-cmt">' + cmt + '</span>';
      if (str) return '<span class="tok-str">' + str + '</span>';
      if (kw)  return '<span class="tok-kw">' + kw + '</span>';
      if (num) return '<span class="tok-num">' + num + '</span>';
      return match;
    });
  }

  // Inline GFM Parser (protects inline code spans first)
  function parseInline(text) {
    const codeSlots = [];
    let working = escapeHTML(text);

    working = working.replace(/`([^`\n]+)`/g, function(_, codeContent) {
      const idx = codeSlots.length;
      codeSlots.push("<code>" + codeContent + "</code>");
      return "\u0000CODE" + idx + "\u0000";
    });

    // Images ![alt](url)
    working = working.replace(/!\[([^\]]*)\]\(([^)\s]+)(?:\s+&quot;([^&]*)&quot;)?\)/g, function(_, alt, rawSrc) {
      const resolved = resolveUrl(rawSrc);
      return '<img src="' + resolved + '" data-raw-src="' + rawSrc + '" alt="' + alt + '" />';
    });

    // Links [text](url)
    working = working.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, function(_, label, href) {
      return '<a href="' + href + '" data-raw-href="' + href + '">' + label + '</a>';
    });

    // Bold + Italic, Bold, Italic, Strikethrough
    working = working.replace(/\*\*\*([^*]+)\*\*\*/g, "<strong><em>$1</em></strong>");
    working = working.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
    working = working.replace(/__([^_]+)__/g, "<strong>$1</strong>");
    working = working.replace(/\*([^*\n]+)\*/g, "<em>$1</em>");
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
        if (i < lines.length) i++; // skip closing fence
        const rawCode = codeLines.join("\n");
        const renderedCode = withSyntaxHighlight ? highlightCode(rawCode, lang) : escapeHTML(rawCode);
        out.push('<pre data-lang="' + escapeHTML(lang) + '"><code>' + renderedCode + '</code></pre>');
        continue;
      }

      // 2. ATX Heading (# .. ######)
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
        out.push("<blockquote>" + parseMarkdown(qLines.join("\n"), withSyntaxHighlight) + "</blockquote>");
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
      return node.nodeValue.replace(/\u00A0/g, " ");
    }
    if (node.nodeType !== Node.ELEMENT_NODE) return "";
    const tag = node.tagName.toUpperCase();
    if (tag === "BR") return "\n";
    if (tag === "INPUT") return "";

    if (tag === "CODE") {
      return "`" + node.textContent + "`";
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
      const t = node.nodeValue.replace(/\u00A0/g, " ").trim();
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
      const raw = codeEl.innerText.replace(/\r\n/g, "\n").replace(/\n$/, "");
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
      // If browser wrapped nested block elements inside a DIV, recurse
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

  function renderAllViewsFromMarkdown() {
    readArticle.innerHTML = parseMarkdown(currentMarkdown, true);
    wysiwygEditor.innerHTML = parseMarkdown(currentMarkdown, false);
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
      wysiwygEditor.innerHTML = parseMarkdown(currentMarkdown, false);
    } else if (currentMode === "split") {
      if (sourceTextarea.value !== currentMarkdown) {
        sourceTextarea.value = currentMarkdown;
      }
      splitPreview.innerHTML = parseMarkdown(currentMarkdown, true);
    }
  }

  // Live Markdown block triggers inside WYSIWYG (# + space, > + space, - + space, ``` + enter)
  function tryApplyWysiwygPrefixShortcut(e) {
    const sel = window.getSelection();
    if (!sel || !sel.isCollapsed || !sel.anchorNode) return false;
    const anchor = sel.anchorNode;
    if (anchor.nodeType !== Node.TEXT_NODE) return false;

    const block = anchor.parentElement ? anchor.parentElement.closest("p, div") : null;
    if (!block || !wysiwygEditor.contains(block)) return false;

    const textBefore = anchor.nodeValue.slice(0, sel.anchorOffset);
    const restText = anchor.nodeValue.slice(sel.anchorOffset);

    if (e.key === " ") {
      const hMatch = textBefore.match(/^(#{1,6})$/);
      if (hMatch) {
        e.preventDefault();
        const h = document.createElement("h" + hMatch[1].length);
        h.textContent = restText || "";
        block.replaceWith(h);
        placeCaretAtStart(h);
        scheduleWysiwygSync();
        return true;
      }
      if (textBefore === ">") {
        e.preventDefault();
        const bq = document.createElement("blockquote");
        const p = document.createElement("p");
        p.textContent = restText || "";
        bq.appendChild(p);
        block.replaceWith(bq);
        placeCaretAtStart(p);
        scheduleWysiwygSync();
        return true;
      }
      if (textBefore === "-" || textBefore === "*") {
        e.preventDefault();
        const ul = document.createElement("ul");
        const li = document.createElement("li");
        li.textContent = restText || "";
        ul.appendChild(li);
        block.replaceWith(ul);
        placeCaretAtStart(li);
        scheduleWysiwygSync();
        return true;
      }
      if (textBefore === "[]" || textBefore === "[ ]" || textBefore === "- [ ]") {
        e.preventDefault();
        const ul = document.createElement("ul");
        const li = document.createElement("li");
        li.className = "task-list-item";
        li.setAttribute("data-task", "true");
        const cb = document.createElement("input");
        cb.type = "checkbox";
        const sp = document.createElement("span");
        sp.textContent = restText || "\u200B";
        li.appendChild(cb);
        li.appendChild(sp);
        ul.appendChild(li);
        block.replaceWith(ul);
        placeCaretAtStart(sp);
        scheduleWysiwygSync();
        return true;
      }
      if (textBefore === "1.") {
        e.preventDefault();
        const ol = document.createElement("ol");
        const li = document.createElement("li");
        li.textContent = restText || "";
        ol.appendChild(li);
        block.replaceWith(ol);
        placeCaretAtStart(li);
        scheduleWysiwygSync();
        return true;
      }
    }

    if (e.key === "Enter") {
      const fence = textBefore.match(/^```([a-zA-Z0-9_-]*)$/);
      if (fence) {
        e.preventDefault();
        const pre = document.createElement("pre");
        pre.setAttribute("data-lang", fence[1] || "");
        const code = document.createElement("code");
        code.textContent = "\n";
        pre.appendChild(code);
        block.replaceWith(pre);
        placeCaretAtStart(code);
        scheduleWysiwygSync();
        return true;
      }
      if (textBefore === "---" || textBefore === "***") {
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
    }
    return false;
  }

  function placeCaretAtStart(el) {
    const range = document.createRange();
    const sel = window.getSelection();
    range.selectNodeContents(el);
    range.collapse(true);
    sel.removeAllRanges();
    sel.addRange(range);
  }

  function scheduleWysiwygSync() {
    if (isApplyingExternal) return;
    if (wysiwygDebounce) clearTimeout(wysiwygDebounce);
    wysiwygDebounce = setTimeout(() => {
      currentMarkdown = serializeBlocks(wysiwygEditor).replace(/\u200B/g, "");
      postToSwift({ type: "contentChanged", markdown: currentMarkdown });
    }, 80);
  }

  wysiwygEditor.addEventListener("keydown", function(e) {
    // Inside <pre>, Enter inserts newline; Cmd+Enter exits code block
    const sel = window.getSelection();
    if (sel && sel.anchorNode) {
      const pre = (sel.anchorNode.nodeType === Node.ELEMENT_NODE ? sel.anchorNode : sel.anchorNode.parentElement)?.closest("pre");
      if (pre && e.key === "Enter") {
        e.preventDefault();
        if (e.metaKey) {
          const p = document.createElement("p");
          p.innerHTML = "<br>";
          pre.insertAdjacentElement("afterend", p);
          placeCaretAtStart(p);
        } else {
          document.execCommand("insertLineBreak");
        }
        scheduleWysiwygSync();
        return;
      }
    }
    tryApplyWysiwygPrefixShortcut(e);
  });

  wysiwygEditor.addEventListener("input", scheduleWysiwygSync);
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

  // Proportional scroll sync in Split mode
  sourceTextarea.addEventListener("scroll", function() {
    const maxSrc = sourceTextarea.scrollHeight - sourceTextarea.clientHeight;
    if (maxSrc <= 0) return;
    const ratio = sourceTextarea.scrollTop / maxSrc;
    const maxPrev = splitPreviewScroll.scrollHeight - splitPreviewScroll.clientHeight;
    splitPreviewScroll.scrollTop = ratio * maxPrev;
  });

  // Intercept external link clicks -> open in system default browser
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
            document.execCommand("insertHTML", false, "<code>" + escapeHTML(sel.toString()) + "</code>");
          }
        } else if (cmd === "link") {
          const sel = window.getSelection();
          const txt = (sel && sel.toString()) || "链接";
          document.execCommand("insertHTML", false, '<a href="https://">' + escapeHTML(txt) + "</a>");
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
