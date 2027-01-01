#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""词芽词书导入规范 v1 校验器。

用法：
    python validate_wordbook.py <词书.wsbook.json>

退出码：0 通过（可带警告）；1 有错误；2 用法或文件读取失败。
规则与 docs/IMPORT_SPEC.md、App 内置校验保持一致。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

FORMAT = "wordsprout-book"
SCHEMA_VERSION = 1

MAX_FILE_BYTES = 8 * 1024 * 1024
MAX_LISTS = 200
MAX_ENTRIES_PER_LIST = 300
MAX_TOTAL_ENTRIES = 20000
MAX_TITLE = 60
MAX_META = 60
MAX_UNIT = 40
MAX_LIST_TITLE = 40
MAX_NO = 8
MAX_WORD = 80
MAX_PHONETIC = 60
MAX_MEANING = 300

WORD_RE = re.compile(r"^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F'’\-/(). ]*$")
PHONETIC_RE = re.compile(r"^/[^/]+/$")
CJK_RE = re.compile(r"[\u4e00-\u9fff]")

TOP_KEYS = {"format", "schemaVersion", "title", "author", "source", "lists"}
LIST_KEYS = {"unit", "title", "entries"}
ENTRY_KEYS = {"no", "word", "phonetic", "meaning", "derivative", "parentNo"}


@dataclass
class Issue:
    level: str
    code: str
    where: str
    message: str


@dataclass
class Report:
    title: str = ""
    units: int = 0
    lists: int = 0
    entries: int = 0
    main_entries: int = 0
    derivatives: int = 0
    errors: list[Issue] = field(default_factory=list)
    warnings: list[Issue] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.errors

    def error(self, code: str, where: str, message: str) -> None:
        self.errors.append(Issue("错误", code, where, message))

    def warn(self, code: str, where: str, message: str) -> None:
        self.warnings.append(Issue("警告", code, where, message))


def _read_str(
    obj: dict,
    key: str,
    *,
    max_len: int,
    required: bool,
    error_code: str,
    rep: Report,
    where: str,
    label: str,
) -> str | None:
    if key not in obj or obj[key] is None:
        if required:
            rep.error(error_code, where, f"缺少 {label}")
        return None
    raw = obj[key]
    if not isinstance(raw, str):
        rep.error(error_code, where, f"{label} 必须是字符串")
        return None
    value = raw.strip()
    if value != raw:
        rep.warn("W04", where, f"{label} 首尾有空白，导入时会自动去除")
    if not value:
        if required:
            rep.error(error_code, where, f"{label} 不能为空")
        return ""
    if len(value) > max_len:
        rep.error(error_code, where, f"{label} 超过 {max_len} 字符（当前 {len(value)}）")
    return value


def validate_book(data: Any) -> Report:
    """按规范 v1 校验已解析的 JSON 对象，返回校验报告。"""
    rep = Report()
    if not isinstance(data, dict):
        rep.error("E01", "文件", "顶层必须是 JSON 对象")
        return rep

    for k in data.keys():
        if k not in TOP_KEYS:
            rep.warn("W05", "顶层", f"未知字段 {k} 已忽略")

    fmt = data.get("format")
    if fmt != FORMAT:
        rep.error("E02", "顶层", f"format 必须是 \"{FORMAT}\"")

    sv = data.get("schemaVersion")
    if type(sv) is not int or sv != SCHEMA_VERSION:
        rep.error("E03", "顶层", f"schemaVersion 必须是整数 {SCHEMA_VERSION}，当前只支持该版本")

    title = _read_str(
        data, "title", max_len=MAX_TITLE, required=True, error_code="E04",
        rep=rep, where="顶层", label="title",
    )
    rep.title = title or ""
    _read_str(
        data, "author", max_len=MAX_META, required=False, error_code="E05",
        rep=rep, where="顶层", label="author",
    )
    _read_str(
        data, "source", max_len=MAX_META, required=False, error_code="E05",
        rep=rep, where="顶层", label="source",
    )

    lists = data.get("lists")
    if not isinstance(lists, list) or len(lists) == 0:
        rep.error("E06", "顶层", "lists 缺失、不是数组或为空")
        return rep
    if len(lists) > MAX_LISTS:
        rep.error("E06", "顶层", f"lists 超过 {MAX_LISTS} 个（当前 {len(lists)}）")
    rep.lists = len(lists)

    units_seen: list[str] = []
    global_words: dict[str, int] = {}
    total = 0

    for li, lst in enumerate(lists, 1):
        loc = f"第 {li} 个 List"
        if not isinstance(lst, dict):
            rep.error("E07", loc, "List 必须是对象")
            continue
        for k in lst.keys():
            if k not in LIST_KEYS:
                rep.warn("W05", loc, f"未知字段 {k} 已忽略")

        unit = _read_str(
            lst, "unit", max_len=MAX_UNIT, required=False, error_code="E07",
            rep=rep, where=loc, label="unit",
        )
        if unit and unit not in units_seen:
            units_seen.append(unit)

        list_title = _read_str(
            lst, "title", max_len=MAX_LIST_TITLE, required=True, error_code="E08",
            rep=rep, where=loc, label="title",
        )
        if list_title:
            loc = f"第 {li} 个 List（{list_title}）"

        entries = lst.get("entries")
        if not isinstance(entries, list) or len(entries) == 0:
            rep.error("E09", loc, "entries 缺失、不是数组或为空")
            continue
        if len(entries) > MAX_ENTRIES_PER_LIST:
            rep.error("E09", loc, f"entries 超过 {MAX_ENTRIES_PER_LIST} 条（当前 {len(entries)}）")
        total += len(entries)

        main_nos: set[str] = set()
        numeric_nos: list[int] = []
        all_numeric = True
        local_words: dict[str, str] = {}  # lower -> word

        for ei, ent in enumerate(entries, 1):
            eloc = f"{loc} 第 {ei} 条"
            if not isinstance(ent, dict):
                rep.error("E10", eloc, "词条必须是对象")
                continue
            for k in ent.keys():
                if k not in ENTRY_KEYS:
                    rep.warn("W05", eloc, f"未知字段 {k} 已忽略")

            raw_deriv = ent.get("derivative")
            if type(raw_deriv) is not bool:
                rep.error("E15", eloc, "derivative 缺失或不是布尔值")
                deriv = raw_deriv is True
            else:
                deriv = raw_deriv
            rep.entries += 1
            if deriv:
                rep.derivatives += 1
            else:
                rep.main_entries += 1

            # no
            raw_no = ent.get("no")
            no: str | None = None
            if raw_no is None:
                rep.error("E11", eloc, "缺少 no")
            elif not isinstance(raw_no, str):
                rep.error("E11", eloc, "no 必须是字符串")
            else:
                no = raw_no.strip()
                if no != raw_no:
                    rep.warn("W04", eloc, "no 首尾有空白，导入时会自动去除")
                if not no:
                    rep.error("E11", eloc, "no 不能为空")
                elif len(no) > MAX_NO:
                    rep.error("E11", eloc, f"no 超过 {MAX_NO} 字符（当前 {len(no)}）")
                if deriv and no != "*":
                    rep.error("E11", eloc, "派生词的 no 必须为 \"*\"")
                if not deriv and no and no != "*":
                    if no in main_nos:
                        rep.error("E11", eloc, f"主词编号 no={no} 在本 List 内重复")
                    else:
                        main_nos.add(no)
                        if no.isascii() and no.isdigit():
                            numeric_nos.append(int(no))
                        else:
                            all_numeric = False
                if not deriv and no == "*":
                    rep.error("E11", eloc, "主词不能使用 no=\"*\"")

            # word
            word = _read_str(
                ent, "word", max_len=MAX_WORD, required=True, error_code="E12",
                rep=rep, where=eloc, label="word",
            )
            if word:
                if not WORD_RE.match(word):
                    rep.error(
                        "E12", eloc,
                        f"word=\"{word}\" 含非法字符（数字/中文/星号等），可能需要清洗 OCR 残留",
                    )
                key = word.lower()
                if key in local_words:
                    rep.error("E17", eloc, f"单词 \"{word}\" 在本 List 内重复")
                else:
                    local_words[key] = word
                    first_list = global_words.get(key)
                    if first_list is None:
                        global_words[key] = li
                    elif first_list != li:
                        rep.warn("W01", eloc, f"单词 \"{word}\" 与第 {first_list} 个 List 重复")

            # phonetic
            if "phonetic" not in ent or ent["phonetic"] is None:
                rep.warn("W02", eloc, "缺音标")
            elif not isinstance(ent["phonetic"], str):
                rep.error("E13", eloc, "phonetic 必须是字符串")
            else:
                raw_ph = ent["phonetic"]
                ph = raw_ph.strip()
                if ph != raw_ph:
                    rep.warn("W04", eloc, "phonetic 首尾有空白，导入时会自动去除")
                if not ph:
                    rep.warn("W02", eloc, "缺音标")
                else:
                    if len(ph) > MAX_PHONETIC:
                        rep.error("E13", eloc, f"phonetic 超过 {MAX_PHONETIC} 字符（当前 {len(ph)}）")
                    if not PHONETIC_RE.match(ph):
                        rep.error("E13", eloc, f"phonetic=\"{ph}\" 必须用 /…/ 包裹且中间不再含 /")

            # meaning
            meaning = _read_str(
                ent, "meaning", max_len=MAX_MEANING, required=True, error_code="E14",
                rep=rep, where=eloc, label="meaning",
            )
            if meaning and not CJK_RE.search(meaning):
                rep.warn("W03", eloc, "meaning 不含中文，请确认是否漏译")

            # parentNo
            raw_parent = ent.get("parentNo")
            if deriv:
                if raw_parent is None:
                    rep.error("E16", eloc, "派生词缺少 parentNo")
                elif not isinstance(raw_parent, str):
                    rep.error("E16", eloc, "parentNo 必须是字符串")
                else:
                    p = raw_parent.strip()
                    if p != raw_parent:
                        rep.warn("W04", eloc, "parentNo 首尾有空白，导入时会自动去除")
                    if not p:
                        rep.error("E16", eloc, "派生词的 parentNo 不能为空")
                    elif p not in main_nos:
                        rep.error(
                            "E16", eloc,
                            f"parentNo=\"{p}\" 未指向本 List 中排在它前面的主词 no",
                        )
            else:
                if raw_parent is not None:
                    if not isinstance(raw_parent, str):
                        rep.error("E16", eloc, "主词不得填写 parentNo")
                    elif raw_parent.strip():
                        rep.error("E16", eloc, "主词不得填写 parentNo")

        if main_nos and numeric_nos and all_numeric:
            expected = list(range(1, len(numeric_nos) + 1))
            if numeric_nos != expected:
                rep.warn("W06", loc, "主词编号不是从 01 起连续递增，已保留原编号")

    if total > MAX_TOTAL_ENTRIES:
        rep.error("E18", "顶层", f"全书词条总数超过 {MAX_TOTAL_ENTRIES}（当前 {total}）")

    rep.units = len(units_seen)
    return rep


def load_and_validate(path: Path) -> Report:
    """读取文件并校验；读取/解析类问题记为 E01。"""
    try:
        size = path.stat().st_size
    except OSError as exc:
        rep = Report()
        rep.error("E01", "文件", f"无法读取文件：{exc}")
        return rep
    if size > MAX_FILE_BYTES:
        rep = Report()
        rep.error("E01", "文件", f"文件超过 8 MiB（当前 {size} 字节）")
        return rep
    try:
        text = path.read_bytes().decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        rep = Report()
        rep.error("E01", "文件", f"不是合法的 UTF-8 文本：{exc}")
        return rep
    except OSError as exc:
        rep = Report()
        rep.error("E01", "文件", f"无法读取文件：{exc}")
        return rep
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        rep = Report()
        rep.error("E01", "文件", f"JSON 解析失败：第 {exc.lineno} 行第 {exc.colno} 列，{exc.msg}")
        return rep
    return validate_book(data)


def format_report(rep: Report) -> str:
    lines: list[str] = []
    lines.append(f"词书：{rep.title or '（未命名）'}")
    lines.append(
        f"结构：{rep.units} 个 Unit / {rep.lists} 个 List / {rep.entries} 条词条"
        f"（主词 {rep.main_entries}，派生 {rep.derivatives}）"
    )
    if rep.ok and not rep.warnings:
        lines.append("结论：通过（0 错误，0 警告）")
    elif rep.ok:
        lines.append(f"结论：通过（0 错误，{len(rep.warnings)} 条警告）")
    else:
        lines.append(f"结论：不通过（{len(rep.errors)} 个错误，{len(rep.warnings)} 条警告）")
    if rep.errors:
        lines.append("")
        lines.append("错误（必须修正后重新校验）：")
        for it in rep.errors:
            lines.append(f"  [{it.code}] {it.where}：{it.message}")
    if rep.warnings:
        lines.append("")
        lines.append("警告（可导入，导入确认时会再次提示）：")
        for it in rep.warnings:
            lines.append(f"  [{it.code}] {it.where}：{it.message}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="词芽词书导入规范 v1 校验器")
    parser.add_argument("file", help="待校验的 .json 词书文件")
    args = parser.parse_args(argv)

    path = Path(args.file)
    if not path.is_file():
        print(f"找不到文件：{path}", file=sys.stderr)
        return 2
    rep = load_and_validate(path)
    print(format_report(rep))
    return 0 if rep.ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
