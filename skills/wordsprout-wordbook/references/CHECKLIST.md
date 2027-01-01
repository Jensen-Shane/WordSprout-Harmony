# 词芽词书交付前复核清单

逐项打勾后再向用户交付：

## 1. 来源与元信息

- [ ] 输入是用户提供的 MinerU Markdown（或已说明处理来源），不是凭空生成的内容。
- [ ] 已查看 Markdown 结构：有独立 `Lesson N` 标题；词表是单行 HTML `<table>...</table>`；数据行第一列为纯数字或 `*`。
- [ ] `title` 与用户要求/原书一致（≤ 60 字符），且不会与已有其他词书重名。
- [ ] `author`（若填写）确实来自用户或原稿，未编造。
- [ ] 输出路径为 `E:\WordSprout\wordbooks\<书名>.wsbook.json`，报告为同名 `.report.txt`。
- [ ] 如输出文件原本已存在，已确认覆盖是否合理或已在交付说明中告知。

## 2. 校验结果

- [ ] `mineru_to_wordbook.py` 退出码为 `0`。
- [ ] 独立运行 `validate_wordbook.py "<json>"` 退出码为 `0`。
- [ ] 报告结论为 `0 错误`。
- [ ] 文件大小 ≤ 8 MiB。
- [ ] 警告逐条看过并能在交付说明中解释：
  - [ ] W01 跨 List 重复：确认是原书重复而非整段粘贴错误。
  - [ ] W02 缺音标：确认可接受或已补。
  - [ ] W03 释义不含中文：已核查处理（通常应修源稿，不应放任）。
  - [ ] W04 / W05：已了解会自动 trim / 忽略。
  - [ ] W06 编号不连续：确认符合原书或已修正。

## 3. 转换备注核查

- [ ] 已读“转换备注”全部条目。
- [ ] `按主词编号回到 01 自动补分 List`：已确认是否需要回源稿补 `Lesson` 标题（否则可能没有 Unit 章节名）。
- [ ] `目录解析到 X 个 Lesson，正文解析到 Y 个 List；章节留空`：已确认是否可接受（需要 Unit 就修源稿标题重跑）。
- [ ] `跳过无法归属的派生词`：若出现，已核查并修正（通常不应有）。
- [ ] 自动修正 `(1)→(l)`、音标合并数量合理，已抽检 1–2 条。

## 4. 结构数量核对

- [ ] Unit 数、List 数与原书目录 / 用户预期一致（例如刘晓燕：10 Unit / 40 List / 3368 条）。
- [ ] 主词数 + 派生数 = 总词条数。
- [ ] 每个 List 词条数在 1–300 之间，总数 ≤ 20000。
- [ ] 抽查三个 List（第 1 个、中间、最后）的首尾词条：单词无乱码、音标 `/…/` 成对、释义含中文且没有串列或截断。
- [ ] 派生词 `derivative: true`、`no: "*"`、`parentNo` 指向同 List 中排在它前面的主词编号；主词没有 `parentNo`。

可用只读抽检命令：

```powershell
$b = Get-Content -LiteralPath "E:\WordSprout\wordbooks\<书名>.wsbook.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$b.title
$b.lists.Count
$b.lists[0].entries | Select-Object -First 5 no,word,phonetic,meaning,derivative,parentNo | Format-Table -AutoSize
$b.lists[[int]($b.lists.Count/2)].entries | Select-Object -Last 3 no,word,phonetic,meaning | Format-Table -AutoSize
$b.lists[-1].entries | Select-Object -Last 3 no,word,phonetic,meaning | Format-Table -AutoSize
(Get-Item -LiteralPath "E:\WordSprout\wordbooks\<书名>.wsbook.json").Length
```

## 5. 交付说明

- [ ] 已给出 JSON 与报告路径。
- [ ] 已给出结构统计（Unit / List / 总词条 / 主词 / 派生）与转换备注要点。
- [ ] 已说明警告数量及处理结论（0 警告也说明）。
- [ ] 已告知导入方式（平板 `Download` → 词芽「词书 → 导入词书」→ 确认；同名 `title` 覆盖会保留学习进度）。
- [ ] 没有把原始 md/PDF 直接说成可导入，也没有要求用户自己编辑 JSON。
