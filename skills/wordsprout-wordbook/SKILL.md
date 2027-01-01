---
name: wordsprout-wordbook
description: 为「词芽」（WordSprout）安卓 / 原生鸿蒙背单词 App 把 MinerU 导出的 Markdown 词书/电子书整理为符合《词芽词书导入规范 v1》的可导入 .wsbook.json：转换、清洗、校验、人工复核并交付导入步骤；也用于检查或修复 .wsbook.json 导入报错、更新已有词芽词书。Use when the user asks to 制作词芽词书、把 MinerU/电子书/词书 md 转成词芽可导入的 JSON、校验或修复词芽词书、把词书导入词芽 App，或更新已有词芽词书。不用于给词芽 App 添加内置词库或修改 App 代码。
---

# 词芽词书制作与导入（wordsprout-wordbook）

把用户提供的原始词书资料（典型为 MinerU 导出的 `.md`）在电脑端处理成**词芽 App 可直接导入的规范 JSON**，并完成校验、人工复核与交付说明。App 本身保持干净：不解析原始文档、不内置词书。

## 核心约束

- **App 只认规范 v1 的 `.wsbook.json`**（`format: "wordsprout-book"`、`schemaVersion: 1`）。不要试图让 App 直接读 PDF/Markdown/Excel，也不要修改 App 代码来放宽校验。
- **不手写词书 JSON，不编造词条、音标或释义**。一律通过转换脚本生成；内容有误时回到源文件或清洗规则修正后重跑。
- **交付前必须 0 错误**；有警告需逐条确认并在交付说明里列出。
- 一本书一个输出文件；输出统一放 `E:\WordSprout\wordbooks\`，命名 `<书名>.wsbook.json` + `<书名>.report.txt`。
- 只处理数据文件；不增删 App 功能、不向安装包内置词书、不绕过校验器。

## 固定路径与工具

| 用途 | 路径 |
|---|---|
| Python | `D:\Anaconda\python.exe` |
| 转换脚本（清洗 + 组装 + 内置校验） | `E:\WordSprout\tools\mineru_to_wordbook.py` |
| 独立校验脚本（与 App 校验同规则） | `E:\WordSprout\tools\validate_wordbook.py` |
| 输出目录 | `E:\WordSprout\wordbooks\` |
| 导入规范（权威规则） | `E:\WordSprout\docs\IMPORT_SPEC.md` |
| 详细说明/步骤（用户文档） | `E:\WordSprout\docs\WORDBOOK_GUIDE.md` |
| 命令环境 | PowerShell 7（`pwsh`） |

> 若 `E:\WordSprout\tools\` 下脚本不存在，先在工程内查找 `mineru_to_wordbook.py` / `validate_wordbook.py`；不要凭空重写一份不一致的校验规则。
>
> 本规范与流程同时适用于安卓版与原生鸿蒙版；原生鸿蒙仓库同样内置 `docs/`、`skills/wordsprout-wordbook/` 与 `tools/` 副本。

## 工作流程

### 第 1 步：接稿与确定元信息

1. 确认输入是用户提供的 MinerU Markdown 文件；先看文件头几行与是否含 `<table>`、独立 `Lesson N` 标题。
   - 快速检查：在 PowerShell 中 `Select-String -LiteralPath "<md>" -Pattern "<table|Lesson\s+\d+" | Select-Object -First 5`。
2. 确定元信息：
   - `title`：用户明确给的书名优先；否则 Markdown 第一个 `# ` 标题；再否则文件名。去掉 Windows 文件名非法字符 `\ / : * ? " < > |` 后作为输出文件名主体。`title` 最多 60 字符。
   - `author`：用户提供或原稿可见的作者；不确定可省略，不要编造。
   - `source`：可写 `MinerU 转换稿清洗 · <日期>`；最多 60 字符。
3. 输出路径：
   - `E:\WordSprout\wordbooks\<书名>.wsbook.json`
   - `E:\WordSprout\wordbooks\<书名>.report.txt`
4. 若同名输出已存在，先备份或在交付说明中说明将被重写；不确定时用新文件名避免覆盖用户旧词书。

### 第 2 步：运行转换

PowerShell 模板：

```powershell
$py = "D:\Anaconda\python.exe"
$tool = "E:\WordSprout\tools\mineru_to_wordbook.py"
$outJson = "E:\WordSprout\wordbooks\<书名>.wsbook.json"
$report = "E:\WordSprout\wordbooks\<书名>.report.txt"

& $py $tool "<MinerU导出的.md>" `
  -o $outJson `
  --title "<书名>" `
  --author "<作者>" `
  --source "MinerU 转换稿清洗 · <yyyy-MM-dd>" `
  --report $report
$code = $LASTEXITCODE
```

- 退出码 `0`：已通过校验并写出 JSON（可带警告）。
- 退出码 `1`：没解析到词表或存在错误，**未写 JSON**；看 stdout/报告排查。
- 退出码 `2`：输入文件/参数问题。
- 随后读取报告：`Get-Content -LiteralPath $report -Raw -Encoding UTF8`；若没有 `--report`，看 stdout。

转换脚本的输入版式前提：正文含独立 `Lesson N` 标题（可带 `#`～`###`），词表为单行 HTML `<table>...</table>`，数据行至少 4 个 `<td>`：`序号 / 单词 / 音标 / 词性及释义`。数据行第一列必须是纯数字或 `*`；表头行自动跳过。

### 第 3 步：审阅报告与转换备注

报告头部示例：

```text
词书：<书名>
结构：10 个 Unit / 40 个 List / 3368 条词条（主词 2181，派生 1187）
结论：通过（0 错误，0 警告）
```

必须检查：

1. **结论 0 错误**。
2. **结构统计**：Unit / List / 总词条 / 主词 / 派生数与原书目录或预期是否相符。
3. **转换备注**：
   - `词形修正 (1)→(l)：N 处`：正常 OCR 修复，抽检确认没有把合法 `(1)` 误改（本书词形通常无合法数字括号）。
   - `音标合并多个 /…/：N 处`：正常；抽检一两条。
   - `按「主词编号回到 01」自动补分 List：N 处`：说明原稿缺 `Lesson` 标题；往往导致目录/正文 Lesson 数不一致、章节留空。若用户需要 Unit 章节信息，回源稿补齐独立 `Lesson N` 标题后重跑；否则在交付说明里明确章节可能缺 Unit。
   - `目录解析到 X 个 Lesson，正文解析到 Y 个 List；章节留空…`：章节名缺失；需要 Unit 就修源稿标题；不需要可接受。
   - `跳过无法归属的派生词：…`：说明该 `*` 行前没有主词（可能标题切分或表顺序错）；必须检查，通常需要修源稿。
4. **警告**（见下表）逐条判断，不能只看“0 错误”。
5. 若没有任何词表：见 `references/ERRORS.md`；常见是 HTML 表被拆多行、没有 `Lesson N`、或不是 MinerU 表格版式，需要根据原稿扩展/调整转换脚本的解析规则（保持规范 v1 校验不变）。

警告判定：

| 警告 | 默认处理 |
|---|---|
| W01 跨 List 重复单词 | 允许；确认不是整段重复粘贴即可 |
| W02 缺音标 | 允许；用户在意可回源稿补，不编造音标 |
| W03 释义不含中文 | **必须重点核查**：多为 OCR 串列/漏译；回源稿修正后重跑，不建议带病导入 |
| W04 字段首尾空白 | 自动 trim，忽略 |
| W05 未知字段 | 导入时忽略；确认不是字段名拼错 |
| W06 主词编号非 01 连续递增 | 原书可保留；若是 OCR 丢行则补源稿 |

### 第 4 步：错误处理

- 有错误时绝不交付当前 JSON，也不削弱 `validate_wordbook.py` 或 App 校验器来“强行通过”。
- 根据报告定位到具体 List/条目，回到源 Markdown 的对应单元格修正；若同一 OCR 模式反复出现，可在 `mineru_to_wordbook.py` 中增加**针对该模式**的清洗规则，再重跑。
- 完整的 E01–E18 / W01–W06 与常见症状排查见 `references/ERRORS.md`。
- 不要求用户手改 JSON；用户说不懂格式时由你处理并说明你改了什么。

### 第 5 步：独立校验 + 人工复核

1. 再跑一遍独立校验，必须退出码 0：

```powershell
& "D:\Anaconda\python.exe" "E:\WordSprout\tools\validate_wordbook.py" $outJson
$code = $LASTEXITCODE   # 0 通过（可带警告）；1 有错误；2 用法/路径问题
```

2. 人工复核（详见 `references/CHECKLIST.md`）：
   - 文件大小 ≤ 8 MiB；
   - 用 PowerShell `ConvertFrom-Json` 读取并确认 `title/lists` 数、第一/中间/最后 List 的首尾词条内容正常；
   - 派生词 `parentNo` 指向同 List 前面的主词；
   - 抽检音标成对 `/…/`、释义含中文且未串列；
   - 若报告中的 List 数与源书明显不符（例如原书 40 个 Lesson 只解析出 1 个 List），不要交付：检查是否缺 `Lesson` 标题或表格行结构不对，修好重跑。

### 第 6 步：交付与导入指引

向用户汇报（简洁）：

- 输出 JSON 绝对路径、报告路径；
- 统计：Unit / List / 词条总数（主词 + 派生）；
- 结论：0 错误；警告 N 条（逐条一句说明是否可接受）；转换备注要点；
- 如做了自动修正（`(1)→(l)`、音标合并等）说明数量；
- 下一步导入步骤：把 `.wsbook.json` 放到平板 `Download`，在「词芽 → 词书 → 导入词书」选择该文件并确认；
- 可选：若设备已连接且用户要求，使用 adb 推送：
  ```powershell
  & "D:\Android_Sdk\platform-tools\adb.exe" push "<输出.wsbook.json>" /sdcard/Download/
  ```
- 提醒：同名 `title` 再次导入会提示覆盖并保留旧学习进度（按单词忽略大小写匹配）；不同书务必用不同 `title`。

## 常见问题与边界

- **用户只给了 PDF/图片/Word，没有 MinerU Markdown**：先说明流程要求，需先用 MinerU 转成 Markdown；若用户已给 MinerU md 直接处理。不要试图让 App 读 PDF，也不要直接凭空手写整本 JSON。
- **版式不是 `Lesson N` + HTML `<table>`**：先读原稿确认表格形式、标题形式；可以调整转换脚本解析逻辑（如支持实际标题格式/表格行），但输出必须继续通过同一套 v1 校验；如果改动较大，先向用户说明并保留原脚本备份。
- **源书单词/释义列错位**：通常是 MinerU 表格单元格识别错误；修源稿或针对该模式加清洗，不要靠猜补全。
- **同名覆盖**：App 按 `title` 识别同一本书，覆盖时保留学习进度；不要把“修订版”和“另一本书”混用同一 `title`。
- **不需要改 App**：本 Skill 只产出词书数据；阶段 1 已明确 App 默认不内置词书。
- 更详细的用户向说明见 `E:\WordSprout\docs\WORDBOOK_GUIDE.md`，规则原文见 `E:\WordSprout\docs\IMPORT_SPEC.md`。
