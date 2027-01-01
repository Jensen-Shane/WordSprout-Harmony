#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 MinerU 导出的 Markdown（HTML 表格）转换为符合「词芽词书导入规范 v1」的 JSON。

用法：
    python mineru_to_wordbook.py <原稿.md> -o <输出.wsbook.json>
        [--title 书名] [--author 作者] [--source 来源说明] [--report 报告.txt]

流程：解析正文里的词表表格 -> 清洗 -> 组装成规范结构 -> 调 validate_wordbook 校验
-> 只有 0 错误才写出 JSON（并打印/保存报告）。退出码：0 通过；1 有错误未写出；2 读取或参数问题。
"""
from __future__ import annotations

import argparse
import html
import re
import sys
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_wordbook import PHONETIC_RE, format_report, validate_book  # noqa: E402

LESSON_HEADING_RE = re.compile(r"^#{0,3}\s*Lesson\s+(\d+)\s*$")
TABLE_RE = re.compile(r"<table>.*?</table>", re.S)
ROW_RE = re.compile(r"<tr[^>]*>(.*?)</tr>", re.S)
CELL_RE = re.compile(r"<td[^>]*>(.*?)</td>", re.S)
TAG_RE = re.compile(r"<[^>]+>")


def clean_cell(raw: str) -> str:
    text = TAG_RE.sub("", raw)
    text = html.unescape(text).replace("\u00a0", " ")
    return re.sub(r"\s+", " ", text).strip()


def clean_word(raw: str) -> tuple[str, bool]:
    word = re.sub(r"\s+", " ", raw).strip()
    word = word.replace("（", "(").replace("）", ")")
    fixed = False
    if "(1)" in word:
        # OCR 把字母 l 误读成数字 1，如 council(1)or / instal(1) / distil(1)
        word = word.replace("(1)", "(l)")
        fixed = True
    return word, fixed


POS_ONLY_RE = re.compile(r"^(?:[a-z]{1,5}\.\s*)+$", re.I)


def clean_phonetic(raw: str) -> tuple[str, bool]:
    ph = re.sub(r"\s+", " ", raw).strip().replace("（", "(").replace("）", ")")
    if not ph:
        return "", False
    if PHONETIC_RE.match(ph):
        return ph, False
    # 混入词性缩写（如 /kəmˈpækt/v./adj. /ˈkɒmpækt/n./adj.）时，按 / 切段，丢掉 n./v./adj. 这类段，再合并读音
    segments = [s.strip() for s in ph.split("/") if s.strip()]
    groups = [s for s in segments if not POS_ONLY_RE.match(s)]
    groups = [g for g in groups if re.search(r"[A-Za-z\u0250-\u02FF]", g)]
    if groups:
        merged = "/" + "; ".join(groups) + "/"
        if PHONETIC_RE.match(merged):
            return merged, True
    return ph, False


def clean_meaning(raw: str) -> str:
    return re.sub(r"\s+", " ", raw).strip()


def parse_toc(lines: list[str]) -> list[tuple[str, str]]:
    """从目录区解析 (Unit 编号, Lesson 编号) 顺序表。"""
    start = end = None
    for i, line in enumerate(lines):
        if start is None and "CONTENTS" in line.upper():
            start = i + 1
        if start is not None and "本书使用方法" in line:
            end = i
            break
    if start is None:
        return []
    if end is None:
        end = len(lines)
    toc: list[tuple[str, str]] = []
    cur_unit: str | None = None
    for line in lines[start:end]:
        s = line.strip()
        m = re.match(r"^Unit\s+(\d+)\b", s)
        if m:
            cur_unit = m.group(1)
            continue
        m = re.match(r"^Lesson\s+(\d+)\b", s)
        if m and cur_unit is not None:
            toc.append((cur_unit, m.group(1)))
    return toc


def find_body_start(lines: list[str]) -> int:
    marker = None
    for i, line in enumerate(lines):
        if "本书使用方法" in line:
            marker = i
    if marker is not None:
        for j in range(marker + 1, len(lines)):
            if LESSON_HEADING_RE.match(lines[j].strip()):
                return j
    for i, line in enumerate(lines):
        if LESSON_HEADING_RE.match(line.strip()):
            return i
    return 0


def new_lesson(book_lesson_no: str | None) -> dict:
    return {
        "book_lesson_no": book_lesson_no,
        "entries": [],
        "last_main_no": None,
        "main_nos": set(),
    }


def convert(md_text: str) -> tuple[list[dict], list[str], dict]:
    """解析 Markdown 正文，返回 (lists, 转换备注, 统计)。"""
    lines = md_text.splitlines()
    start = find_body_start(lines)
    body = lines[start:]

    toc = parse_toc(lines)
    lessons: list[dict] = []
    cur: dict | None = None
    notes: list[str] = []
    stats = {"word_fixed": 0, "phonetic_fixed": 0, "skipped_tables": 0, "auto_lists": 0}

    for line in body:
        stripped = line.strip()
        m = LESSON_HEADING_RE.match(stripped)
        if m:
            cur = new_lesson(m.group(1))
            lessons.append(cur)
            continue
        if "<table" not in stripped:
            continue
        tables = TABLE_RE.findall(stripped)
        if not tables:
            continue
        for tbl in tables:
            rows = []
            for rm in ROW_RE.finditer(tbl):
                cells = [clean_cell(c) for c in CELL_RE.findall(rm.group(1))]
                if len(cells) < 4:
                    continue
                first = cells[0]
                if first == "*" or re.fullmatch(r"\d+", first):
                    rows.append(cells)
            if not rows:
                continue
            if cur is None:
                stats["skipped_tables"] += 1
                continue
            for cells in rows:
                no_raw = cells[0].strip()
                is_deriv = no_raw == "*"
                # 标题缺失的兜底：主词编号回到 01 视为新 List 开始
                if (
                    not is_deriv
                    and no_raw == "01"
                    and "01" in cur["main_nos"]
                ):
                    cur = new_lesson(None)
                    lessons.append(cur)
                    stats["auto_lists"] += 1

                word, word_fixed = clean_word(cells[1])
                phonetic, ph_fixed = clean_phonetic(cells[2])
                meaning = clean_meaning(cells[3])
                if word_fixed:
                    stats["word_fixed"] += 1
                if ph_fixed:
                    stats["phonetic_fixed"] += 1

                if is_deriv:
                    parent = cur["last_main_no"]
                    if parent is None:
                        notes.append(f"跳过无法归属的派生词：{word}（前面没有主词）")
                        continue
                    entry = {
                        "no": "*",
                        "word": word,
                        "meaning": meaning,
                        "derivative": True,
                        "parentNo": parent,
                    }
                else:
                    entry = {
                        "no": no_raw,
                        "word": word,
                        "meaning": meaning,
                        "derivative": False,
                    }
                    cur["main_nos"].add(no_raw)
                    cur["last_main_no"] = no_raw
                if phonetic:
                    entry["phonetic"] = phonetic
                    # 重新排序为规范建议的字段顺序
                    entry = {
                        "no": entry["no"],
                        "word": entry["word"],
                        "phonetic": entry["phonetic"],
                        "meaning": entry["meaning"],
                        "derivative": entry["derivative"],
                        **({"parentNo": entry["parentNo"]} if is_deriv else {}),
                    }
                cur["entries"].append(entry)

    lessons = [ls for ls in lessons if ls["entries"]]
    lists_out: list[dict] = []
    if toc and len(toc) == len(lessons):
        for idx, ls in enumerate(lessons):
            unit_no, _book_lesson_no = toc[idx]
            lists_out.append(
                {
                    "unit": f"Unit {unit_no}",
                    "title": f"List {idx + 1}",
                    "entries": ls["entries"],
                }
            )
    else:
        notes.append(
            f"目录解析到 {len(toc)} 个 Lesson，正文解析到 {len(lessons)} 个 List；章节留空，List 按全局序号命名"
        )
        for idx, ls in enumerate(lessons):
            lists_out.append({"title": f"List {idx + 1}", "entries": ls["entries"]})

    if stats["word_fixed"]:
        notes.append(f"词形修正 (1)→(l)：{stats['word_fixed']} 处")
    if stats["phonetic_fixed"]:
        notes.append(f"音标合并多个 /…/：{stats['phonetic_fixed']} 处")
    if stats["auto_lists"]:
        notes.append(f"按「主词编号回到 01」自动补分 List：{stats['auto_lists']} 处")
    if stats["skipped_tables"]:
        notes.append(f"正文前跳过的词表（封面/示例）：{stats['skipped_tables']} 张")
    return lists_out, notes, stats


def default_title(md_text: str, fallback: str) -> str:
    for line in md_text.splitlines():
        s = line.strip()
        if s.startswith("# "):
            title = s[2:].strip()
            if title:
                return title[:60]
    return fallback[:60]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="MinerU Markdown -> 词芽词书规范 JSON")
    parser.add_argument("input", help="MinerU 导出的 .md 文件")
    parser.add_argument("-o", "--output", required=True, help="输出的 .wsbook.json 路径")
    parser.add_argument("--title", default="", help="书名（默认取 Markdown 第一个一级标题）")
    parser.add_argument("--author", default="", help="作者，可省略")
    parser.add_argument("--source", default="", help="来源说明，可省略")
    parser.add_argument("--report", default="", help="把校验报告另存为文本文件")
    args = parser.parse_args(argv)

    in_path = Path(args.input)
    if not in_path.is_file():
        print(f"找不到输入文件：{in_path}", file=sys.stderr)
        return 2
    try:
        md_text = in_path.read_text(encoding="utf-8-sig")
    except (OSError, UnicodeDecodeError) as exc:
        print(f"无法读取输入文件：{exc}", file=sys.stderr)
        return 2

    lists_out, notes, stats = convert(md_text)
    if not lists_out:
        print("没有从正文解析到任何词表，请检查是否是 MinerU 导出的 Markdown。", file=sys.stderr)
        return 1

    title = (args.title.strip() or default_title(md_text, in_path.stem))[:60]
    source = (args.source.strip() or f"MinerU md 转换（{date.today().isoformat()}）")[:60]
    book: dict = {"format": "wordsprout-book", "schemaVersion": 1, "title": title}
    if args.author.strip():
        book["author"] = args.author.strip()[:60]
    book["source"] = source
    book["lists"] = lists_out

    rep = validate_book(book)
    report_text = format_report(rep)
    if notes:
        report_text += "\n\n转换备注：\n" + "\n".join(f"  - {n}" for n in notes)

    print(report_text)
    if args.report:
        report_path = Path(args.report)
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(report_text + "\n", encoding="utf-8")
        print(f"\n报告已写入：{report_path}")

    if not rep.ok:
        print("\n校验未通过：未写出 JSON。请修正后重跑。", file=sys.stderr)
        return 1

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    import json

    out_path.write_text(
        json.dumps(book, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    size_kb = out_path.stat().st_size / 1024
    print(f"\n已写出：{out_path}（{size_kb:.1f} KB）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
