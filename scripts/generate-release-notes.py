#!/usr/bin/env python3
"""Generate structured Chinese GitHub Release notes from git commit history."""

import argparse
import re
import subprocess
import sys
from pathlib import Path


def run_git(*args: str) -> str:
    res = subprocess.run(
        ["git", *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        check=False,
    )
    return res.stdout.strip()


def find_previous_tag(current_tag: str) -> str:
    # Try finding the nearest tag reachable before HEAD (excluding current_tag if already tagged)
    tags_raw = run_git("tag", "--merged", "HEAD", "--sort=-version:refname")
    tags = [t.strip() for t in tags_raw.splitlines() if t.strip()]
    for tag in tags:
        if tag != current_tag:
            return tag
    return ""


def parse_commits(rev_range: str):
    sep_rec = "\x1e"
    sep_field = "\x1f"
    fmt = f"%h{sep_field}%s{sep_field}%b{sep_rec}"
    raw = run_git("log", rev_range, "--no-merges", f"--pretty=format:{fmt}")
    commits = []
    for rec in raw.split(sep_rec):
        rec = rec.strip()
        if not rec:
            continue
        parts = rec.split(sep_field)
        if len(parts) < 2:
            continue
        sha = parts[0].strip()
        subject = parts[1].strip()
        body = parts[2].strip() if len(parts) > 2 else ""
        commits.append((sha, subject, body))
    return commits


PREFIX_RE = re.compile(r"^(feat|fix|style|perf|refactor|ci|docs|chore|test)(?:\(([^)]+)\))?!?:\s*(.+)$", re.IGNORECASE)


def categorize(subject: str):
    m = PREFIX_RE.match(subject)
    if not m:
        return "other", subject
    kind = m.group(1).lower()
    desc = m.group(3).strip()
    if kind == "feat":
        return "feat", desc
    if kind == "fix":
        return "fix", desc
    if kind in ("style", "perf", "refactor"):
        return "ux", desc
    return "other", desc


def format_entry(sha: str, desc: str, body: str) -> str:
    lines = [f"- {desc} (`{sha}`)"]
    if body:
        for b in body.splitlines():
            b = b.strip()
            if b.startswith("- ") or b.startswith("* "):
                lines.append(f"  - {b[2:].strip()}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True, help="Release tag name, e.g. v1.0.9")
    parser.add_argument("--repo", default="congqianv/MDE", help="GitHub owner/repo")
    parser.add_argument("--output", required=True, help="Output markdown file path")
    args = parser.parse_args()

    prev_tag = find_previous_tag(args.tag)
    if prev_tag:
        commits = parse_commits(f"{prev_tag}..HEAD")
    else:
        commits = parse_commits("HEAD")[:10]
    if not commits:
        commits = parse_commits("HEAD")[:1]

    buckets = {
        "feat": [],
        "fix": [],
        "ux": [],
        "other": [],
    }

    for sha, subject, body in commits:
        cat, desc = categorize(subject)
        buckets[cat].append(format_entry(sha, desc, body))

    sections = [f"## MDE {args.tag} 更新说明\n"]

    ordered = [
        ("feat", "### ✨ 新增功能"),
        ("fix", "### 🐛 问题修复"),
        ("ux", "### 🎨 界面与体验优化"),
        ("other", "### 🔧 构建与维护"),
    ]

    has_any = False
    for key, heading in ordered:
        if buckets[key]:
            has_any = True
            sections.append(heading + "\n\n" + "\n".join(buckets[key]) + "\n")

    if not has_any:
        sections.append("### 🔧 更新内容\n\n- 常规构建与稳定性优化。\n")

    sections.append(
        "### 📦 安装与更新\n\n"
        "- **已安装 MDE**：打开应用后，标题栏检测到新版本时直接点击提示（或菜单栏 `MDE → 检查更新…`）即可一键在线更新并重启。\n"
        "- **全新安装**：下载下方 `MDE.dmg`（支持 Apple Silicon 与 Intel 双架构），打开后将 `MDE.app` 拖入「应用程序」文件夹即可。\n"
    )

    if prev_tag:
        compare_url = f"https://github.com/{args.repo}/compare/{prev_tag}...{args.tag}"
        sections.append(f"**完整变更对比**：[{prev_tag}...{args.tag}]({compare_url})\n")

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(sections), encoding="utf-8")
    print(f"Generated Chinese release notes at {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
