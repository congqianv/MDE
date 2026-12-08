import Foundation

public enum JSONHTMLBuilder {
    public static func buildHTML(initialTheme: AppTheme, initialMode: JSONViewMode) -> String {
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
    --muted: #8f8f8f;
    --subtle: #666666;
    --border: #383838;
    --gutter-bg: #272727;
    --row-hover: rgba(255, 255, 255, 0.055);
    --guide: rgba(255, 255, 255, 0.10);
    --pill-bg: #323232;
    --key: #79c0ff;
    --str: #a5d6a7;
    --num: #f2cc60;
    --bool: #d2a8ff;
    --null: #9a9a9a;
    --brace: #b4b4b4;
    --accent: #4da3ff;
    --err-bg: rgba(248, 81, 73, 0.16);
    --err-fg: #ff7b72;
    --match-bg: rgba(242, 204, 96, 0.28);
    --match-active: rgba(255, 166, 87, 0.55);
    --selection: rgba(77, 163, 255, 0.28);
    color-scheme: dark;
  }

  :root[data-theme="light"] {
    --bg: #ffffff;
    --fg: #1f2328;
    --muted: #6e7781;
    --subtle: #9ca3af;
    --border: #e5e7eb;
    --gutter-bg: #ffffff;
    --row-hover: rgba(0, 0, 0, 0.04);
    --guide: rgba(0, 0, 0, 0.09);
    --pill-bg: #f3f4f6;
    --key: #0550ae;
    --str: #116329;
    --num: #953800;
    --bool: #8250df;
    --null: #6e7781;
    --brace: #57606a;
    --accent: #0969da;
    --err-bg: rgba(207, 34, 46, 0.10);
    --err-fg: #cf222e;
    --match-bg: rgba(255, 212, 59, 0.38);
    --match-active: rgba(255, 152, 0, 0.55);
    --selection: rgba(9, 105, 218, 0.18);
    color-scheme: light;
  }

  * { box-sizing: border-box; }
  ::selection { background: var(--selection); }

  html, body {
    margin: 0;
    padding: 0;
    width: 100%;
    height: 100%;
    background: var(--bg);
    color: var(--fg);
    font-family: "SF Mono", ui-monospace, Menlo, Monaco, "PingFang SC", monospace;
    font-size: 13px;
    line-height: 1.52;
    -webkit-font-smoothing: antialiased;
    overflow: hidden;
    transition: background-color 0.16s ease, color 0.16s ease;
  }

  ::-webkit-scrollbar { width: 7px; height: 7px; }
  ::-webkit-scrollbar-track { background: transparent; }
  ::-webkit-scrollbar-thumb { background: rgba(128, 128, 128, 0.24); border-radius: 4px; }
  ::-webkit-scrollbar-thumb:hover { background: rgba(128, 128, 128, 0.42); }

  .hidden { display: none !important; }

  /* ==================== 1. Tree Preview Mode ==================== */
  #tree-scroll {
    width: 100%;
    height: 100%;
    overflow: auto;
    padding: 14px clamp(20px, 4vw, 56px) 84px clamp(20px, 4vw, 56px);
  }

  #tree-root {
    max-width: 1360px;
    margin: 0 auto;
    font-size: 13px;
    line-height: 1.54;
  }

  .j-node {
    display: block;
  }

  .j-row {
    display: flex;
    align-items: baseline;
    gap: 4px;
    padding: 1.5px 6px;
    border-radius: 5px;
    white-space: nowrap;
    position: relative;
  }
  .j-row:hover {
    background: var(--row-hover);
  }

  .j-toggle {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    width: 14px;
    height: 14px;
    color: var(--muted);
    cursor: pointer;
    user-select: none;
    flex-shrink: 0;
    font-size: 10px;
  }
  .j-toggle:hover { color: var(--fg); }
  .j-toggle-spacer {
    display: inline-block;
    width: 14px;
    flex-shrink: 0;
  }

  .j-children {
    margin-left: 7px;
    padding-left: 14px;
    border-left: 1px solid var(--guide);
  }

  .j-key { color: var(--key); }
  .j-idx { color: var(--muted); font-size: 11.5px; margin-right: 4px; user-select: none; }
  .j-punct { color: var(--brace); }
  .j-brace { color: var(--brace); }
  .j-str { color: var(--str); white-space: pre-wrap; word-break: break-word; }
  .j-num { color: var(--num); }
  .j-bool { color: var(--bool); }
  .j-null { color: var(--null); font-style: italic; }

  .j-val-editable {
    cursor: text;
    border-radius: 3px;
    padding: 0 2px;
  }
  .j-val-editable:hover {
    background: rgba(128, 128, 128, 0.14);
  }

  .j-inline-input {
    font-family: inherit;
    font-size: inherit;
    line-height: inherit;
    color: var(--fg);
    background: var(--pill-bg);
    border: 1px solid var(--accent);
    border-radius: 4px;
    padding: 0 5px;
    outline: none;
    min-width: 80px;
  }

  .j-summary {
    color: var(--muted);
    background: var(--pill-bg);
    border-radius: 4px;
    padding: 0 6px;
    font-size: 11px;
    margin: 0 4px;
    cursor: pointer;
    user-select: none;
  }
  .j-meta-count {
    color: var(--subtle);
    font-size: 11px;
    margin-left: 6px;
    user-select: none;
  }

  .j-actions {
    margin-left: auto;
    padding-left: 14px;
    display: none;
    align-items: center;
    gap: 6px;
    flex-shrink: 0;
  }
  .j-row:hover .j-actions {
    display: inline-flex;
  }

  .j-act-btn {
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
    font-size: 11px;
    color: var(--muted);
    background: var(--pill-bg);
    border: none;
    border-radius: 4px;
    padding: 1px 6px;
    cursor: pointer;
  }
  .j-act-btn:hover { color: var(--fg); }

  .j-more-btn {
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
    font-size: 11.5px;
    color: var(--accent);
    background: transparent;
    border: 1px dashed var(--border);
    border-radius: 5px;
    padding: 2px 10px;
    margin: 4px 0 4px 18px;
    cursor: pointer;
  }
  .j-more-btn:hover { background: var(--row-hover); }

  .j-error-banner {
    max-width: 680px;
    margin: 32px auto;
    padding: 16px 20px;
    border-radius: 10px;
    background: var(--err-bg);
    border: 1px solid rgba(248, 81, 73, 0.35);
    color: var(--err-fg);
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
    font-size: 13px;
    line-height: 1.6;
  }
  .j-error-banner button {
    margin-top: 10px;
    padding: 4px 12px;
    border-radius: 6px;
    border: 1px solid var(--err-fg);
    background: transparent;
    color: var(--err-fg);
    cursor: pointer;
    font-size: 12px;
  }

  mark.j-hit {
    background: var(--match-bg);
    color: inherit;
    border-radius: 2px;
    padding: 0 1px;
  }
  mark.j-hit.j-hit-active {
    background: var(--match-active);
  }

  /* ==================== 2. Formatted Indented Code Editor Mode ==================== */
  #code-shell {
    display: flex;
    width: 100%;
    height: 100%;
    overflow: hidden;
    background: var(--bg);
  }

  #code-gutter {
    width: 54px;
    flex-shrink: 0;
    overflow: hidden;
    padding: 12px 10px 84px 6px;
    text-align: right;
    color: var(--muted);
    background: var(--gutter-bg);
    border-right: 1px solid var(--border);
    user-select: none;
    font-size: 12.5px;
    line-height: 1.52;
  }

  .g-ln {
    height: 19.76px; /* exact 13px * 1.52 */
    line-height: 19.76px;
    padding-right: 4px;
    opacity: 0.65;
  }
  .g-ln.g-active {
    color: var(--fg);
    opacity: 1;
    font-weight: 500;
  }
  .g-ln.g-err {
    color: var(--err-fg);
    background: var(--err-bg);
    border-radius: 3px;
    opacity: 1;
    font-weight: 600;
  }

  #code-stage {
    position: relative;
    flex: 1;
    min-width: 0;
    height: 100%;
    overflow: hidden;
  }

  #code-highlight,
  #code-textarea {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    margin: 0;
    padding: 12px 24px 84px 16px;
    font-family: "SF Mono", ui-monospace, Menlo, Monaco, "PingFang SC", monospace;
    font-size: 13px;
    line-height: 19.76px; /* lockstep exact pixel line-height = 1.52 * 13px */
    tab-size: 2;
    white-space: pre;
    overflow: auto;
    border: none;
    outline: none;
    letter-spacing: 0;
    word-spacing: 0;
  }

  #code-highlight {
    pointer-events: none;
    color: var(--fg);
    background: transparent;
    overflow: hidden;
  }

  #code-textarea {
    background: transparent;
    color: transparent;
    caret-color: var(--fg);
    resize: none;
    -webkit-text-fill-color: transparent;
  }

  .code-line-span {
    display: block;
    min-height: 19.76px;
    height: 19.76px;
  }
  .code-line-span.line-err {
    background: var(--err-bg);
  }

  .ig {
    display: inline-block;
    border-left: 1px solid var(--guide);
    height: 19.76px;
    vertical-align: top;
  }

  #toast {
    position: fixed;
    bottom: 18px;
    left: 50%;
    transform: translateX(-50%);
    background: var(--pill-bg);
    color: var(--fg);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 5px 12px;
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
    font-size: 12px;
    opacity: 0;
    pointer-events: none;
    transition: opacity 0.16s ease;
    box-shadow: 0 6px 18px rgba(0, 0, 0, 0.25);
    z-index: 30;
  }
  #toast.show { opacity: 1; }
</style>
</head>
<body>
  <!-- 1. Tree Preview -->
  <div id="tree-scroll">
    <div id="tree-root"></div>
  </div>

  <!-- 2. Formatted Indented Code Editor -->
  <div id="code-shell" class="hidden">
    <div id="code-gutter"></div>
    <div id="code-stage">
      <pre id="code-highlight" aria-hidden="true"></pre>
      <textarea id="code-textarea" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off" placeholder="输入或粘贴 JSON 内容…"></textarea>
    </div>
  </div>

  <div id="toast"></div>

<script>
(function() {
  let rawText = "";
  let parsedData = null;
  let parseError = null; // { message, line, col }
  let currentMode = "\#(initialMode.rawValue)";
  let searchQuery = "";
  let searchHits = [];
  let activeHitIdx = 0;
  let isApplyingExternal = false;
  let highlightTimer = null;
  let toastTimer = null;
  let expandedPaths = new Set(["$"]);
  let forceAllExpanded = false;
  let forceCollapsedDepth = null;

  const treeScroll = document.getElementById("tree-scroll");
  const treeRoot = document.getElementById("tree-root");
  const codeShell = document.getElementById("code-shell");
  const codeGutter = document.getElementById("code-gutter");
  const codeHighlight = document.getElementById("code-highlight");
  const codeTextarea = document.getElementById("code-textarea");
  const toastEl = document.getElementById("toast");

  function postToSwift(payload) {
    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.jsonBridge) {
      window.webkit.messageHandlers.jsonBridge.postMessage(payload);
    }
  }

  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add("show");
    if (toastTimer) clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove("show"), 1600);
  }

  function escapeHTML(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function computeErrorLine(text, err) {
    const msg = String(err && err.message ? err.message : err);
    // WebKit / JSC format: "... line 12 column 5" or position N
    const lineMatch = msg.match(/line\s+(\d+)/i);
    if (lineMatch) {
      return Number(lineMatch[1]);
    }
    const posMatch = msg.match(/position\s+(\d+)/i);
    if (posMatch) {
      const pos = Number(posMatch[1]);
      return text.slice(0, pos).split("\n").length;
    }
    return 1;
  }

  function validateRawText(text) {
    if (!text || !text.trim()) {
      parsedData = null;
      parseError = { message: "空 JSON 文件", line: 1 };
      postValidation();
      return false;
    }
    try {
      parsedData = JSON.parse(text);
      parseError = null;
      postValidation();
      postOutline();
      return true;
    } catch (err) {
      parsedData = null;
      parseError = {
        message: err && err.message ? err.message : "JSON 语法错误",
        line: computeErrorLine(text, err)
      };
      postValidation();
      return false;
    }
  }

  function postValidation() {
    const lineCount = rawText ? rawText.split("\n").length : 0;
    postToSwift({
      type: "jsonValidation",
      valid: !parseError,
      errorLine: parseError ? parseError.line : 0,
      errorMessage: parseError ? parseError.message : "",
      lineCount: lineCount
    });
  }

  function postOutline() {
    const items = [];
    if (parsedData && typeof parsedData === "object") {
      if (Array.isArray(parsedData)) {
        const limit = Math.min(parsedData.length, 60);
        for (let i = 0; i < limit; i++) {
          const v = parsedData[i];
          const typeLabel = Array.isArray(v) ? ("[" + v.length + "]") : (v && typeof v === "object" ? ("{" + Object.keys(v).length + "}") : typeof v);
          items.push({ path: "$[" + i + "]", label: "[" + i + "]", meta: typeLabel, level: 0 });
        }
      } else {
        const keys = Object.keys(parsedData).slice(0, 100);
        for (const k of keys) {
          const v = parsedData[k];
          let meta = typeof v;
          if (v === null) meta = "null";
          else if (Array.isArray(v)) meta = "[" + v.length + "]";
          else if (typeof v === "object") meta = "{" + Object.keys(v).length + "}";
          const path = makeChildPath("$", k, false);
          items.push({ path: path, label: k, meta: meta, level: 0 });
          if (v && typeof v === "object" && !Array.isArray(v)) {
            const subKeys = Object.keys(v).slice(0, 20);
            for (const sk of subKeys) {
              const sv = v[sk];
              let sm = typeof sv;
              if (sv === null) sm = "null";
              else if (Array.isArray(sv)) sm = "[" + sv.length + "]";
              else if (typeof sv === "object") sm = "{" + Object.keys(sv).length + "}";
              items.push({ path: makeChildPath(path, sk, false), label: sk, meta: sm, level: 1 });
            }
          }
        }
      }
    }
    postToSwift({ type: "jsonOutline", items: items });
  }

  function makeChildPath(parentPath, key, isArrayIndex) {
    if (isArrayIndex) return parentPath + "[" + key + "]";
    if (/^[a-zA-Z_$][a-zA-Z0-9_$]*$/.test(key)) {
      return parentPath + "." + key;
    }
    return parentPath + "[" + JSON.stringify(key) + "]";
  }

  // ==================== Code Syntax Highlighting with Continuous Indent Guides ====================

  function tokenizeJSONLine(lineText, errFlag) {
    // Extract leading 2-space indent blocks for clean continuous vertical guide lines
    const leadingMatch = lineText.match(/^( +)/);
    let indentHTML = "";
    let rest = lineText;
    if (leadingMatch) {
      const spaces = leadingMatch[1];
      rest = lineText.slice(spaces.length);
      let idx = 0;
      while (idx + 2 <= spaces.length) {
        indentHTML += '<span class="ig">  </span>';
        idx += 2;
      }
      if (idx < spaces.length) {
        indentHTML += " ".repeat(spaces.length - idx);
      }
    }

    const escaped = escapeHTML(rest);
    // Tokenize JSON keys, string values, booleans, null, numbers, braces
    const tokenRe = /(&quot;(?:\\.|[^&]|&(?!quot;))*&quot;)(\s*:)?|\b(true|false)\b|\b(null)\b|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)|([{}[\],:])/g;
    let highlighted = escaped.replace(tokenRe, function(m, strTok, colonAfter, boolTok, nullTok, numTok, punctTok) {
      if (strTok) {
        if (colonAfter) {
          return '<span class="j-key">' + strTok + '</span><span class="j-punct">' + colonAfter + '</span>';
        }
        return '<span class="j-str">' + strTok + '</span>';
      }
      if (boolTok) return '<span class="j-bool">' + boolTok + '</span>';
      if (nullTok) return '<span class="j-null">' + nullTok + '</span>';
      if (numTok) return '<span class="j-num">' + numTok + '</span>';
      if (punctTok) return '<span class="j-brace">' + punctTok + '</span>';
      return m;
    });

    if (searchQuery) {
      highlighted = applySearchMarksToHTML(highlighted, searchQuery);
    }

    return '<span class="code-line-span' + (errFlag ? ' line-err' : '') + '">' + indentHTML + (highlighted || " ") + '</span>';
  }

  function applySearchMarksToHTML(htmlStr, query) {
    const safeQ = query.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    if (!safeQ) return htmlStr;
    const re = new RegExp(safeQ, "gi");
    // Only highlight text outside HTML tags
    return htmlStr.replace(/(<[^>]+>)|([^<]+)/g, function(m, tag, text) {
      if (tag) return tag;
      return text.replace(re, match => '<mark class="j-hit">' + match + '</mark>');
    });
  }

  function getCaretLineNumber() {
    const pos = codeTextarea.selectionStart || 0;
    return codeTextarea.value.slice(0, pos).split("\n").length;
  }

  function renderCodeView() {
    const lines = codeTextarea.value.split("\n");
    const activeLine = getCaretLineNumber();
    const errLine = parseError ? parseError.line : -1;

    // Render gutter line numbers
    const gutterParts = new Array(lines.length);
    for (let i = 0; i < lines.length; i++) {
      const ln = i + 1;
      let cls = "g-ln";
      if (ln === errLine) cls += " g-err";
      else if (ln === activeLine) cls += " g-active";
      gutterParts[i] = '<div class="' + cls + '">' + ln + '</div>';
    }
    codeGutter.innerHTML = gutterParts.join("");

    // Render formatted syntax-highlighted layer (guard extremely huge >500KB single-pass lag)
    if (codeTextarea.value.length <= 450000) {
      const htmlLines = new Array(lines.length);
      for (let i = 0; i < lines.length; i++) {
        htmlLines[i] = tokenizeJSONLine(lines[i], (i + 1) === errLine);
      }
      codeHighlight.innerHTML = htmlLines.join("");
    } else {
      codeHighlight.textContent = codeTextarea.value;
    }

    syncCodeScroll();
    if (searchQuery && currentMode === "code") {
      refreshSearchHits(codeHighlight);
    }
  }

  function syncCodeScroll() {
    codeHighlight.scrollTop = codeTextarea.scrollTop;
    codeHighlight.scrollLeft = codeTextarea.scrollLeft;
    codeGutter.scrollTop = codeTextarea.scrollTop;
  }

  function scheduleCodeRender() {
    if (highlightTimer) clearTimeout(highlightTimer);
    highlightTimer = setTimeout(renderCodeView, 16);
  }

  // ==================== Tree View Rendering (Lazy & Inline Editable) ====================

  function highlightPlainText(text) {
    const esc = escapeHTML(text);
    if (!searchQuery) return esc;
    const safeQ = searchQuery.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    return esc.replace(new RegExp(safeQ, "gi"), m => '<mark class="j-hit">' + m + '</mark>');
  }

  function subtreeMatchesQuery(val, keyName, qLower) {
    if (keyName !== null && String(keyName).toLowerCase().includes(qLower)) return true;
    if (val === null) return "null".includes(qLower);
    if (typeof val !== "object") return String(val).toLowerCase().includes(qLower);
    if (Array.isArray(val)) {
      for (let i = 0; i < Math.min(val.length, 400); i++) {
        if (subtreeMatchesQuery(val[i], null, qLower)) return true;
      }
      return false;
    }
    const keys = Object.keys(val);
    for (let i = 0; i < Math.min(keys.length, 400); i++) {
      if (subtreeMatchesQuery(val[keys[i]], keys[i], qLower)) return true;
    }
    return false;
  }

  function shouldExpandNode(path, depth, val) {
    if (forceAllExpanded) return true;
    if (forceCollapsedDepth !== null) return depth < forceCollapsedDepth;
    if (searchQuery) {
      return subtreeMatchesQuery(val, null, searchQuery.toLowerCase());
    }
    if (expandedPaths.has(path)) return true;
    return depth < 2;
  }

  function setValueAtPath(rootObj, pathSteps, newVal) {
    if (pathSteps.length === 0) {
      parsedData = newVal;
      return;
    }
    let cur = rootObj;
    for (let i = 0; i < pathSteps.length - 1; i++) {
      cur = cur[pathSteps[i]];
    }
    cur[pathSteps[pathSteps.length - 1]] = newVal;
  }

  function commitTreeMutation() {
    rawText = JSON.stringify(parsedData, null, 2);
    codeTextarea.value = rawText;
    validateRawText(rawText);
    renderTreeView();
    postToSwift({ type: "contentChanged", text: rawText });
  }

  function startInlineValueEdit(valSpan, currentVal, pathSteps) {
    const input = document.createElement("input");
    input.type = "text";
    input.className = "j-inline-input";
    input.value = typeof currentVal === "string" ? currentVal : JSON.stringify(currentVal);
    const estWidth = Math.max(90, Math.min(420, input.value.length * 8.5 + 24));
    input.style.width = estWidth + "px";

    let finished = false;
    function finish(commit) {
      if (finished) return;
      finished = true;
      if (!commit) {
        renderTreeView();
        return;
      }
      const raw = input.value;
      let nextVal;
      if (typeof currentVal === "string") {
        // Allow changing string to literal if user explicitly wraps or types valid JSON boolean/null/number?
        // Keep string editing intuitive: editing a string saves as string!
        nextVal = raw;
      } else {
        try {
          nextVal = JSON.parse(raw);
        } catch (_) {
          nextVal = raw; // Fallback to string if user typed non-numeric text
        }
      }
      setValueAtPath(parsedData, pathSteps, nextVal);
      commitTreeMutation();
      showToast("已更新字段值");
    }

    input.addEventListener("keydown", function(e) {
      if (e.key === "Enter") {
        e.preventDefault();
        finish(true);
      } else if (e.key === "Escape") {
        e.preventDefault();
        finish(false);
      }
    });
    input.addEventListener("blur", function() {
      finish(true);
    });

    valSpan.replaceWith(input);
    input.focus();
    input.select();
  }

  function buildTreeNode(val, keyLabel, isArrayItem, path, pathSteps, depth, isLast) {
    const wrapper = document.createElement("div");
    wrapper.className = "j-node";
    wrapper.setAttribute("data-path", path);

    const isObj = val !== null && typeof val === "object";
    const isArr = Array.isArray(val);
    const comma = isLast ? "" : ",";

    const row = document.createElement("div");
    row.className = "j-row";

    if (isObj) {
      const keys = isArr ? null : Object.keys(val);
      const count = isArr ? val.length : keys.length;
      const openCh = isArr ? "[" : "{";
      const closeCh = isArr ? "]" : "}";
      let expanded = count > 0 && shouldExpandNode(path, depth, val);

      const toggle = document.createElement("span");
      toggle.className = "j-toggle";
      toggle.textContent = count === 0 ? "" : (expanded ? "▾" : "▸");
      row.appendChild(toggle);

      appendKeyPrefix(row, keyLabel, isArrayItem);

      const openSpan = document.createElement("span");
      openSpan.className = "j-brace";
      openSpan.textContent = openCh;
      row.appendChild(openSpan);

      const summary = document.createElement("span");
      summary.className = "j-summary";
      summary.textContent = isArr ? (count + " items") : (count + " keys");
      if (expanded || count === 0) summary.classList.add("hidden");
      row.appendChild(summary);

      const closeInline = document.createElement("span");
      closeInline.className = "j-brace";
      closeInline.textContent = closeCh + comma;
      if (expanded && count > 0) closeInline.classList.add("hidden");
      row.appendChild(closeInline);

      const metaCount = document.createElement("span");
      metaCount.className = "j-meta-count";
      metaCount.textContent = isArr ? (count + " items") : (count + " keys");
      if (!expanded || count === 0) metaCount.classList.add("hidden");
      row.appendChild(metaCount);

      appendRowActions(row, path, val);
      wrapper.appendChild(row);

      if (count > 0) {
        const childrenBox = document.createElement("div");
        childrenBox.className = "j-children";
        const closeBlockRow = document.createElement("div");
        closeBlockRow.className = "j-row";
        closeBlockRow.innerHTML = '<span class="j-toggle-spacer"></span><span class="j-brace">' + closeCh + comma + '</span>';

        let renderedCount = 0;
        const CHUNK_SIZE = 120;

        function renderChunk() {
          const existingBtn = childrenBox.querySelector(":scope > .j-more-btn");
          if (existingBtn) existingBtn.remove();

          const end = Math.min(count, renderedCount + CHUNK_SIZE);
          const frag = document.createDocumentFragment();
          for (let i = renderedCount; i < end; i++) {
            const cKey = isArr ? i : keys[i];
            const cVal = isArr ? val[i] : val[cKey];
            const cPath = makeChildPath(path, cKey, isArr);
            const cSteps = pathSteps.concat([cKey]);
            frag.appendChild(buildTreeNode(cVal, cKey, isArr, cPath, cSteps, depth + 1, i === count - 1));
          }
          childrenBox.appendChild(frag);
          renderedCount = end;

          if (renderedCount < count) {
            const moreBtn = document.createElement("button");
            moreBtn.className = "j-more-btn";
            moreBtn.textContent = "展开剩余 " + (count - renderedCount) + " 项…";
            moreBtn.onclick = function() { renderChunk(); };
            childrenBox.appendChild(moreBtn);
          }
        }

        function setExpanded(nextState) {
          expanded = nextState;
          forceAllExpanded = false;
          forceCollapsedDepth = null;
          if (expanded) {
            expandedPaths.add(path);
            if (renderedCount === 0) renderChunk();
            childrenBox.classList.remove("hidden");
            closeBlockRow.classList.remove("hidden");
            summary.classList.add("hidden");
            closeInline.classList.add("hidden");
            metaCount.classList.remove("hidden");
            toggle.textContent = "▾";
          } else {
            expandedPaths.delete(path);
            childrenBox.classList.add("hidden");
            closeBlockRow.classList.add("hidden");
            summary.classList.remove("hidden");
            closeInline.classList.remove("hidden");
            metaCount.classList.add("hidden");
            toggle.textContent = "▸";
          }
        }

        if (expanded) {
          renderChunk();
        } else {
          childrenBox.classList.add("hidden");
          closeBlockRow.classList.add("hidden");
        }

        toggle.onclick = () => setExpanded(!expanded);
        summary.onclick = () => setExpanded(true);

        wrapper.appendChild(childrenBox);
        wrapper.appendChild(closeBlockRow);
      }
    } else {
      const spacer = document.createElement("span");
      spacer.className = "j-toggle-spacer";
      row.appendChild(spacer);

      appendKeyPrefix(row, keyLabel, isArrayItem);

      const valSpan = document.createElement("span");
      valSpan.className = "j-val-editable";
      if (val === null) {
        valSpan.classList.add("j-null");
        valSpan.innerHTML = highlightPlainText("null");
      } else if (typeof val === "string") {
        valSpan.classList.add("j-str");
        valSpan.innerHTML = '"' + highlightPlainText(val) + '"';
      } else if (typeof val === "number") {
        valSpan.classList.add("j-num");
        valSpan.innerHTML = highlightPlainText(String(val));
      } else if (typeof val === "boolean") {
        valSpan.classList.add("j-bool");
        valSpan.innerHTML = highlightPlainText(String(val));
      }
      valSpan.title = "双击直接修改该值";
      valSpan.addEventListener("dblclick", function(e) {
        e.stopPropagation();
        startInlineValueEdit(valSpan, val, pathSteps);
      });
      row.appendChild(valSpan);

      if (comma) {
        const cSpan = document.createElement("span");
        cSpan.className = "j-punct";
        cSpan.textContent = comma;
        row.appendChild(cSpan);
      }

      appendRowActions(row, path, val);
      wrapper.appendChild(row);
    }

    return wrapper;
  }

  function appendKeyPrefix(row, keyLabel, isArrayItem) {
    if (keyLabel === null) return;
    if (isArrayItem) {
      const idxSpan = document.createElement("span");
      idxSpan.className = "j-idx";
      idxSpan.textContent = String(keyLabel);
      row.appendChild(idxSpan);
    } else {
      const keySpan = document.createElement("span");
      keySpan.className = "j-key";
      keySpan.innerHTML = '"' + highlightPlainText(String(keyLabel)) + '"';
      row.appendChild(keySpan);

      const colon = document.createElement("span");
      colon.className = "j-punct";
      colon.textContent = ": ";
      row.appendChild(colon);
    }
  }

  function appendRowActions(row, path, val) {
    const actions = document.createElement("span");
    actions.className = "j-actions";

    const pathBtn = document.createElement("button");
    pathBtn.className = "j-act-btn";
    pathBtn.textContent = "复制路径";
    pathBtn.onclick = function(e) {
      e.stopPropagation();
      postToSwift({ type: "copyText", text: path });
      showToast("已复制路径 " + path);
    };
    actions.appendChild(pathBtn);

    const valBtn = document.createElement("button");
    valBtn.className = "j-act-btn";
    valBtn.textContent = "复制值";
    valBtn.onclick = function(e) {
      e.stopPropagation();
      const str = typeof val === "string" ? val : JSON.stringify(val, null, 2);
      postToSwift({ type: "copyText", text: str });
      showToast("已复制值");
    };
    actions.appendChild(valBtn);

    row.appendChild(actions);
  }

  function renderTreeView() {
    treeRoot.innerHTML = "";
    if (parseError) {
      const banner = document.createElement("div");
      banner.className = "j-error-banner";
      banner.innerHTML =
        '<div><strong>JSON 语法错误（第 ' + parseError.line + ' 行）</strong></div>' +
        '<div style="margin-top:4px;opacity:0.9">' + escapeHTML(parseError.message) + '</div>';
      const btn = document.createElement("button");
      btn.textContent = "切换到源码编辑修复";
      btn.onclick = function() {
        postToSwift({ type: "requestCodeMode" });
      };
      banner.appendChild(btn);
      treeRoot.appendChild(banner);
      return;
    }

    if (parsedData === undefined) return;
    treeRoot.appendChild(buildTreeNode(parsedData, null, false, "$", [], 0, true));

    if (searchQuery && currentMode === "tree") {
      refreshSearchHits(treeRoot);
    }
  }

  function refreshSearchHits(container) {
    searchHits = Array.from(container.querySelectorAll("mark.j-hit"));
    activeHitIdx = 0;
    updateActiveHit();
    postToSwift({
      type: "searchMatches",
      total: searchHits.length,
      current: searchHits.length > 0 ? 1 : 0
    });
  }

  function updateActiveHit() {
    searchHits.forEach((el, i) => {
      el.classList.toggle("j-hit-active", i === activeHitIdx);
    });
    if (searchHits[activeHitIdx]) {
      searchHits[activeHitIdx].scrollIntoView({ behavior: "smooth", block: "center" });
    }
  }

  function syncModeVisibility() {
    treeScroll.classList.toggle("hidden", currentMode !== "tree");
    codeShell.classList.toggle("hidden", currentMode !== "code");
    if (currentMode === "tree") {
      renderTreeView();
    } else {
      if (codeTextarea.value !== rawText) {
        codeTextarea.value = rawText;
      }
      renderCodeView();
      codeTextarea.focus();
    }
  }

  // ==================== Code Editor Events (Smart Indentation & Tab) ====================

  codeTextarea.addEventListener("input", function() {
    if (isApplyingExternal) return;
    rawText = codeTextarea.value;
    validateRawText(rawText);
    scheduleCodeRender();
    postToSwift({ type: "contentChanged", text: rawText });
  });

  codeTextarea.addEventListener("scroll", syncCodeScroll);
  codeTextarea.addEventListener("click", scheduleCodeRender);
  codeTextarea.addEventListener("keyup", function(e) {
    if (["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Home", "End"].includes(e.key)) {
      scheduleCodeRender();
    }
  });

  codeTextarea.addEventListener("keydown", function(e) {
    if (e.key === "Tab") {
      e.preventDefault();
      const start = codeTextarea.selectionStart;
      const end = codeTextarea.selectionEnd;
      codeTextarea.setRangeText("  ", start, end, "end");
      codeTextarea.dispatchEvent(new Event("input"));
      return;
    }

    // Smart auto-indent on Enter matching formatted 2-space JSON style
    if (e.key === "Enter") {
      e.preventDefault();
      const start = codeTextarea.selectionStart;
      const end = codeTextarea.selectionEnd;
      const val = codeTextarea.value;
      const lineStart = val.lastIndexOf("\n", start - 1) + 1;
      const currentLineBefore = val.slice(lineStart, start);
      const indentMatch = currentLineBefore.match(/^( *)/);
      const baseIndent = indentMatch ? indentMatch[1] : "";
      const trimmedBefore = currentLineBefore.trimEnd();
      const nextChar = val.slice(end, end + 1);

      if ((trimmedBefore.endsWith("{") && nextChar === "}") || (trimmedBefore.endsWith("[") && nextChar === "]")) {
        const insertion = "\n" + baseIndent + "  \n" + baseIndent;
        codeTextarea.setRangeText(insertion, start, end, "end");
        const cursorPos = start + 1 + baseIndent.length + 2;
        codeTextarea.setSelectionRange(cursorPos, cursorPos);
      } else {
        const extra = (trimmedBefore.endsWith("{") || trimmedBefore.endsWith("[")) ? "  " : "";
        const insertion = "\n" + baseIndent + extra;
        codeTextarea.setRangeText(insertion, start, end, "end");
      }
      codeTextarea.dispatchEvent(new Event("input"));
    }
  });

  // ==================== Public Bridge API ====================

  window.MDEJSON = {
    setDocument: function(text) {
      isApplyingExternal = true;
      rawText = text || "";
      expandedPaths = new Set(["$"]);
      forceAllExpanded = false;
      forceCollapsedDepth = null;
      const isValid = validateRawText(rawText);
      // If a valid JSON file is single-line minified, display cleanly with 2-space formatted indentation
      if (isValid && !rawText.includes("\n") && rawText.trim().length > 40) {
        rawText = JSON.stringify(parsedData, null, 2);
      }
      codeTextarea.value = rawText;
      syncModeVisibility();
      treeScroll.scrollTop = 0;
      codeTextarea.scrollTop = 0;
      syncCodeScroll();
      isApplyingExternal = false;
    },
    setTheme: function(theme) {
      document.documentElement.setAttribute("data-theme", theme);
    },
    setMode: function(mode) {
      currentMode = mode;
      syncModeVisibility();
    },
    formatPretty: function() {
      try {
        const obj = JSON.parse(rawText);
        parsedData = obj;
        parseError = null;
        rawText = JSON.stringify(obj, null, 2);
        codeTextarea.value = rawText;
        postValidation();
        postOutline();
        syncModeVisibility();
        postToSwift({ type: "contentChanged", text: rawText });
        showToast("已格式化为 2 空格缩进");
      } catch (err) {
        validateRawText(rawText);
        showToast("存在语法错误，请先修正第 " + (parseError ? parseError.line : 1) + " 行");
      }
    },
    minifyJSON: function() {
      try {
        const obj = JSON.parse(rawText);
        parsedData = obj;
        parseError = null;
        rawText = JSON.stringify(obj);
        codeTextarea.value = rawText;
        postValidation();
        postOutline();
        syncModeVisibility();
        postToSwift({ type: "contentChanged", text: rawText });
        showToast("已压缩为单行 JSON");
      } catch (err) {
        validateRawText(rawText);
        showToast("存在语法错误，无法压缩");
      }
    },
    expandAll: function() {
      forceAllExpanded = true;
      forceCollapsedDepth = null;
      if (currentMode === "tree") renderTreeView();
    },
    collapseAll: function() {
      forceAllExpanded = false;
      forceCollapsedDepth = 1;
      expandedPaths = new Set(["$"]);
      if (currentMode === "tree") renderTreeView();
    },
    search: function(q) {
      searchQuery = (q || "").trim();
      if (!searchQuery) {
        searchHits = [];
        activeHitIdx = 0;
        postToSwift({ type: "searchMatches", total: 0, current: 0 });
      }
      if (currentMode === "tree") {
        renderTreeView();
      } else {
        renderCodeView();
      }
    },
    stepSearch: function(delta) {
      if (!searchHits.length) return;
      activeHitIdx = (activeHitIdx + delta + searchHits.length) % searchHits.length;
      updateActiveHit();
      postToSwift({
        type: "searchMatches",
        total: searchHits.length,
        current: activeHitIdx + 1
      });
    },
    scrollToPath: function(path) {
      if (currentMode === "tree") {
        const target = treeRoot.querySelector('[data-path="' + CSS.escape(path) + '"]');
        if (target) {
          target.scrollIntoView({ behavior: "smooth", block: "center" });
          const row = target.querySelector(":scope > .j-row");
          if (row) {
            row.style.background = "var(--selection)";
            setTimeout(() => { row.style.background = ""; }, 900);
          }
        }
      } else {
        // Jump to the matching key line in formatted code view
        const keyPart = path.split(".").pop().replace(/^\[|\]$/g, "").replace(/^"|"$/g, "");
        const lines = codeTextarea.value.split("\n");
        const needle = '"' + keyPart + '"';
        const lineIdx = lines.findIndex(l => l.includes(needle));
        if (lineIdx >= 0) {
          codeTextarea.scrollTop = Math.max(0, lineIdx * 19.76 - 80);
          syncCodeScroll();
        }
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
