# 词芽词书导入指南（详细说明与步骤）

- 对应规范：[`docs/IMPORT_SPEC.md`](./IMPORT_SPEC.md)（《词芽词书导入规范 v1》，安卓版与原生鸿蒙版通用）
- 自动化 Skill：`wordsprout-wordbook`（工程内 `skills/wordsprout-wordbook/`，同时安装在用户 Skill 目录）
- 适用环境：Windows 本机 + PowerShell 7 + Anaconda Python（`D:\Anaconda\python.exe`）
- 核心原则：**App 只认符合规范 v1 的 `.wsbook.json`，默认不内置任何词书。** PDF、MinerU 导出的 Markdown、Excel 等原始资料一律先在电脑上处理、校验通过后再导入。

---

## 0. 整体流程

```text
原始电子书（PDF 等）
        │  MinerU 解析
        ▼
MinerU Markdown（.md，含 HTML 词表）
        │  tools/mineru_to_wordbook.py（清洗 + 组装 + 内置校验）
        ▼
规范 JSON（书名.wsbook.json） + 校验报告（书名.report.txt）
        │  tools/validate_wordbook.py（独立复核，必须 0 错误）
        ▼
人工复核（数量、章节、抽检词条、警告）
        │  传到平板（adb push / 文件传输）
        ▼
词芽 App：词书 → 导入词书 → 确认 → 导入成功
```

分工说明：

- **原始文档不进入 App**：App 不解析 PDF、不做 OCR、不联网下载词书，避免把 App 做重、做脏。
- **不手写 JSON**：几百上千条词条由脚本生成；人工只负责确认书名信息、处理源文件或清洗规则、复核结果。
- **同名覆盖**：App 按 `title` 判断是否同一本词书。重复导入同一 `title` 时，按单词（忽略大小写）继承旧学习进度；不同书不要取相同 `title`。

---

## 1. 准备：MinerU Markdown 需要长什么样

转换脚本 `tools/mineru_to_wordbook.py` 目前针对**带 `Lesson N` 标题 + HTML `<table>` 词表**的 MinerU Markdown（刘晓燕词书就是这种版式）。

一个可识别的片段如下（每个 `<table>...</table>` 要完整位于**同一行**）：

```markdown
Lesson 1

<table>
<tr><td>序号</td><td>单词</td><td>音标</td><td>词性及释义</td></tr>
<tr><td>01</td><td>ambition</td><td>/æmˈbɪʃn/</td><td>n.野心;雄心,抱负</td></tr>
<tr><td>*</td><td>ambitious</td><td>/æmˈbɪʃəs/</td><td>adj.有雄心的,有抱负的</td></tr>
</table>
```

> 实际 MinerU 输出里整张表通常在同一个长行内，上面为了可读拆了行；判断标准是脚本按“单行”匹配 `<table>.*?</table>`。

脚本依赖的结构：

| 元素 | 要求 | 缺失时的后果 |
|---|---|---|
| 词表 | HTML `<table>`，每个数据行有至少 4 个 `<td>`：`序号 / 单词 / 音标 / 词性及释义` | 解析不到词表，转换失败 |
| 表头行 | 第一列不是数字也不是 `*` 的行会被自动跳过（如“序号/单词/音标/词性及释义”） | 正常，无需删除 |
| List 标题 | 独立一行的 `Lesson N`（可带 `#`～`###` 标题符号，大小写必须为 `Lesson`） | 脚本会跳过标题前的表；会用“主词编号回到 01”尝试自动补分 List |
| 目录（可选） | 含 `CONTENTS` 的一段，之后到 `本书使用方法` 之前列出 `Unit N` / `Lesson N` | 没有目录或数量对不上时：缺少 `unit` 章节信息，List 仍按 `List 1…N` 编号 |
| 续表 | 同一 Lesson 下的后续 `<table>` 会自然并入当前 List | 正常，无需手工合并 |

如果换了一本版式不同的书（比如没有 `Lesson`、表格是 Markdown 竖线表、或列顺序不同），不要硬改 JSON：先检查原稿，必要时修改/扩展 `tools/mineru_to_wordbook.py` 的解析与清洗规则，再重新生成并校验。

---

## 2. 第一步：运行转换脚本

在 PowerShell 7 中执行（路径含空格或中文时加引号）：

```powershell
& "D:\Anaconda\python.exe" "E:\WordSprout\tools\mineru_to_wordbook.py" `
  "<MinerU导出的.md>" `
  -o "E:\WordSprout\wordbooks\<书名>.wsbook.json" `
  --title "<书名>" `
  --author "<作者>" `
  --source "<来源说明>" `
  --report "E:\WordSprout\wordbooks\<书名>.report.txt"
```

参数说明：

| 参数 | 必填 | 说明 |
|---|---|---|
| 输入 `.md` | 是 | MinerU 导出的 Markdown 文件路径 |
| `-o` / `--output` | 是 | 输出的规范 JSON 路径，建议统一放 `E:\WordSprout\wordbooks\`，命名 `书名.wsbook.json` |
| `--title` | 否 | 书名（最多 60 字符）；省略时取 Markdown 第一个 `# ` 一级标题，再不行取文件名 |
| `--author` | 否 | 作者（最多 60 字符） |
| `--source` | 否 | 来源说明（最多 60 字符）；省略时自动写 `MinerU md 转换（日期）` |
| `--report` | 否 | 把校验报告另存为文本文件，强烈建议保存 |

已有示例（刘晓燕六级核心词）：

```powershell
& "D:\Anaconda\python.exe" "E:\WordSprout\tools\mineru_to_wordbook.py" `
  "E:\学习资料\课程分类\英语\六级\26英语六级-核心词-艾宾浩斯抗遗忘打卡--刘晓燕.pdf-cbfb3a03-5d42-4b60-af50-9b143a194b0b\MinerU_markdown_202701011431933_44f774e4.md" `
  -o "E:\WordSprout\wordbooks\六级英语核心词（刘晓燕）.wsbook.json" `
  --title "六级英语核心词·艾宾浩斯抗遗忘打卡（刘晓燕）" `
  --author "刘晓燕" `
  --source "MinerU 转换稿清洗 · 2027-01-01" `
  --report "E:\WordSprout\wordbooks\六级英语核心词（刘晓燕）.report.txt"
```

转换脚本退出码：

| 退出码 | 含义 |
|---|---|
| `0` | 通过校验并已写出 JSON（可能带警告） |
| `1` | 没有解析到任何词表，或存在错误（**不会写出/覆盖 JSON**） |
| `2` | 参数错误或输入文件读不了 |

脚本只有在内部校验 **0 错误** 时才写 JSON，所以一旦报错退出，旧文件不会被破坏，修好后重跑即可。

---

## 3. 第二步：读懂校验报告

转换时控制台和 `--report` 文件都会给出同样格式的报告。示例：

```text
词书：六级英语核心词·艾宾浩斯抗遗忘打卡（刘晓燕）
结构：10 个 Unit / 40 个 List / 3368 条词条（主词 2181，派生 1187）
结论：通过（0 错误，0 警告）

转换备注：
  - 词形修正 (1)→(l)：3 处
  - 音标合并多个 /…/：2 处
```

重点看四项：

1. **结论**：交付前必须是 `0 错误`；警告可以有，但要逐条确认。
2. **结构数字**：Unit 数、List 数、总词条、主词/派生数；与书本目录/预期比对（例如刘晓燕为 10 Unit / 40 List / 3368 条）。
3. **转换备注**：脚本自动做过哪些修正；出现“自动补分 List”“章节留空”“跳过无法归属的派生词”等备注时要人工核查。
4. **错误/警告清单**：错误必须修；警告按第 7 节判断是否可接受。

### 转换脚本自动完成的清洗

| 场景 | 脚本行为 |
|---|---|
| 表头行、目录、封面、示例打卡表 | 只接受第一列为纯数字或 `*` 的数据行；`Lesson` 标题出现前的表跳过并计入备注 |
| 单元格 HTML 标签、`&nbsp;`、多余空白 | 去标签、反转义、全角空格转半角、压缩空白后去首尾空白 |
| `(续表)` | 不产生新 List，续表行继续归入当前 Lesson |
| 同一 Lesson 下出现多个表 | 按行序合并到当前 List |
| 标题缺失 / OCR 丢标题 | 同一 Lesson 内主词编号再次回到 `01` 时，自动拆成新 List，并在备注里写 `自动补分 List：N 处` |
| `(1)` | 视作 OCR 把字母 `l` 认成数字 `1`，改写为 `(l)`（如 `instal(1)` → `instal(l)`），并计入备注 |
| 全角括号 `（` `）` | 统一为半角 `(` `)`（单词与音标字段） |
| 音标混入词性缩写，如 `/kəmˈpækt/v./adj.` | 按 `/` 分段，丢掉纯词性段（`n.` `v.` `adj.` 等），把读音段合并成 `/读音1; 读音2/`，并计入备注 |
| 派生词 `*` | 挂到当前 List 中**紧邻的上一个主词**的编号上（`parentNo`）；前面没有主词时跳过并在备注说明 |
| 目录映射 | 目录 `Unit N` / `Lesson N` 数量与正文解析出的 List 数一致时，写入 `unit: "Unit N"`；否则章节留空，只按全局 `List 1…N` 命名并写备注 |

注意：脚本不会凭空翻译或补全释义；它只做结构化与清洗。

---

## 4. 第三步：人工复核（导入前必做）

校验器能保证“格式合法”，但不能保证“内容没被 OCR 搞错”。导入 App 前按下面清单快速复核：

- [ ] **书名/作者/来源**正确，且 `title` 不会和已有其他词书重名。
- [ ] **Unit / List 数量**与书一致；若报告备注说“章节留空”或“自动补分 List”，确认是否可以接受（需要章节名时回原稿补 `Lesson N` 标题后重跑）。
- [ ] **总词条数**合理，主词/派生数量比例与原书相近。
- [ ] **抽检 3 个 List**：首个、中间、最后一个 List 的开头与结尾各看 1–2 条，确认单词无乱码、音标成对 `/…/`、释义列没有串列。
- [ ] **派生词**抽查：`derivative: true` 的 `parentNo` 指向同 List 前面的主词编号，释义没有错位。
- [ ] **警告逐条看过**：
  - `W01` 跨 List 重复单词：原书常见（同一词在不同 List 再出现），确认不是重复粘贴即可；
  - `W02` 缺音标：接受或回原稿补；
  - `W03` 释义不含中文：**高度警惕**，通常是 OCR 把列弄串或释义缺失，建议回原稿修正；
  - `W04` 字段首尾空白：导入会自动 trim，可忽略；
  - `W05` 未知字段：会被忽略，确认不是写错字段名；
  - `W06` 主词编号不连续：原书可能故意跳号，确认后可保留。
- [ ] **文件大小** ≤ 8 MiB（文本 JSON 通常远小于此）。

PowerShell 快速抽检示例（只读）：

```powershell
$b = Get-Content -LiteralPath "E:\WordSprout\wordbooks\书名.wsbook.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$b.lists.Count
$b.lists[0].entries | Select-Object -First 8 no,word,phonetic,meaning,derivative,parentNo | Format-Table -AutoSize
$b.lists[-1].entries | Select-Object -Last 5 no,word,phonetic,meaning | Format-Table -AutoSize
```

也可以在导入 App 后到「词书」页逐 List 抽查详情，App 内也能编辑单条词条。

---

## 5. 第四步：独立校验

转换脚本已内置校验，但交付前再单独跑一次复核（可反复执行）：

```powershell
& "D:\Anaconda\python.exe" "E:\WordSprout\tools\validate_wordbook.py" `
  "E:\WordSprout\wordbooks\书名.wsbook.json"
```

- 退出码 `0`：通过（可带警告）
- 退出码 `1`：有错误，必须修正
- 退出码 `2`：路径/用法问题

校验规则与 App 内置校验器一致，以 [`docs/IMPORT_SPEC.md`](./IMPORT_SPEC.md) 为准。

---

## 6. 第五步：传到平板并导入词芽 App

### 6.1 传输文件

USB 连接平板（开启文件传输）直接复制到平板的 `Download` 文件夹；或使用 adb：

```powershell
# 查看已连接设备（可选）
& "D:\Android_Sdk\platform-tools\adb.exe" devices

# 推送到平板“下载”目录；多设备时加 -s <序列号>
& "D:\Android_Sdk\platform-tools\adb.exe" push `
  "E:\WordSprout\wordbooks\书名.wsbook.json" /sdcard/Download/
```

### 6.2 在 App 内导入

1. 打开词芽，进入 **词书** 页（今日页空库时也可点「去导入词书」跳到词书页）。
2. 点击 **导入词书**（右上角按钮或空态中央按钮；设置页也有「导入词书」入口）。
3. 在系统文件选择器里打开左侧「下载」，选中刚传上去的 `书名.wsbook.json`。
4. 查看确认对话框：
   - 书名、作者、Unit/List 数、主词/派生数；
   - 若存在警告会逐条列出（允许继续导入）；
   - 有错误则不会进入确认页，而是显示错误清单（不会写入任何数据）。
5. 点击 **导入**。
6. 若已有同 `title` 词书，会弹出「覆盖导入词书？」：
   - 确认覆盖：按单词（忽略大小写）匹配旧词书保留学习进度；
   - 取消：不修改原词书。
7. 成功页点「去词书页查看」，在词书页展开 Unit/List 检查词条；可点词条编辑。

导入完成后 App 已将词书存入本地 SQLite，平板 `Download` 里的 `.wsbook.json` 可以删除，不影响 App 内数据。

---

## 7. 常见错误与排查

| 现象/编号 | 可能原因 | 处理 |
|---|---|---|
| 转换提示「没有从正文解析到任何词表」 | 源文件不是 HTML `<table>`；表被拆成多行；没有 `Lesson N` 标题；不是 MinerU 导出的 md | 打开原稿确认结构；补 `Lesson N`；表需单行 `<table>…</table>`；必要时扩展转换脚本 |
| `E01` | JSON 不存在/超过 8 MiB/编码不是 UTF-8/JSON 语法错/顶层不是对象 | 重新用脚本生成，不要手写；确认文件来自转换输出 |
| `E02` / `E03` | `format` 或 `schemaVersion` 被改动/版本不支持 | `format` 必须 `wordsprout-book`，`schemaVersion` 必须整数 `1` |
| `E04` / `E05` | 书名空白/超 60；作者或来源超 60 | 重跑时用更短的 `--title/--author/--source` |
| `E06` / `E08` / `E09` | List 数为空或超 200；List 标题空白/超 40；某 List 词条为 0 或超 300 | 检查原稿章节标题；单 List 超 300 条需拆分或调整源结构 |
| `E11` | `no` 缺失/超 8/同 List 主词编号重复；派生词 `no` 不是 `*` | 常见于续表/重复行；回原稿删重复数据行或修正编号 |
| `E12` | `word` 含数字、中文、星号、非法符号，或超 80 字符；OCR 残留 | 看报告定位到具体 List/条目，在源 Markdown 对应单元格修正；若同一模式批量出现，改 `clean_word` 规则后重跑（不要放宽到接受非法字符） |
| `E13` | 音标没有 `/…/` 包裹、内部还有 `/`、超 60 字符、非字符串 | 检查源音标单元格；缺音标可留空（变 `W02`）；多个读音混词性时看 `clean_phonetic` 是否漏清洗 |
| `E14` | 释义缺失/空白或超 300 字符 | 回原稿补全或拆分过长释义；确认列没串 |
| `E15` | `derivative` 不是 JSON 布尔值 | 只会出现在手改或缺字段生成的 JSON；删掉重跑脚本 |
| `E16` | 派生词 `parentNo` 缺失、指向不存在/在后面的主词；或主词错填 `parentNo` | 通常是派生词前没有主词，或自动拆 List 把主词切到前一段；检查原稿顺序与 Lesson 标题 |
| `E17` | 同一个 List 内单词重复（忽略大小写） | 原稿重复行或 OCR 重复；删重复行；若确实要保留两个相同拼写需人工决定（App 同 List 不接受重复） |
| `E18` | 全书超过 20000 条 | 拆分成多本词书（不同 `title`）或确认是否误把非词表内容解析进来 |
| `W01` | 跨 List 重复单词 | 允许；确认不是整段重复粘贴即可 |
| `W02` | 缺音标 | 允许；想补齐就回原稿，或接受后在 App 详情里手动编辑 |
| `W03` | 释义不含中文 | 多半是 OCR 串列/漏译；建议回原稿修正后重跑，不要直接带病导入 |
| `W06` | 主词编号不是 01 连续递增 | 原书编号方式如此可保留；若是 OCR 丢行导致跳号，回原稿补行 |
| Unit 章节没显示 / List 数比预期多或少 | 目录与正文 Lesson 数对不上；缺标题触发自动补分 List | 看报告“转换备注”；回原稿补齐/修正独立 `Lesson N` 标题，使正文 Lesson 数与目录一致 |
| 导入 App 提示错误清单 | App 内置校验器与脚本同规则；可能是文件不是脚本最新输出或被外部改过 | 重新运行转换 + `validate_wordbook.py`，确认 0 错误后再导入 |
| 同名书提示覆盖 | `title` 相同即视为同一本 | 若是新版修订：覆盖会按单词保留进度，确认即可；若是另一本书：重跑时改 `--title` |

---

## 8. 规范速查（v1）

### 8.1 硬限制

| 项目 | 限制 |
|---|---|
| 扩展名/编码 | `.json`（建议 `书名.wsbook.json`），UTF-8（可带 BOM） |
| 文件大小 | ≤ 8 MiB |
| List 数 | 1–200 |
| 单 List 词条数 | 1–300 |
| 全书词条总数 | ≤ 20000 |
| 字段长度 | `title` 60；`author`/`source` 60；`unit` 40；List `title` 40；`no` 8；`word` 80；`phonetic` 60；`meaning` 300 |
| `word` 允许字符 | 以拉丁字母开头（含重音拉丁字母 U+00C0–U+024F），之后允许拉丁字母、空格、`-`、`'`、`’`、`/`、`(`、`)`、`.`；不得含数字、中文、`*` |
| `phonetic` | 有值时必须形如 `/…/`，内部不再含 `/`，长度 ≤ 60 |
| 派生词 | `derivative: true`，`no: "*"`，`parentNo` 必须等于本 List 中排在它前面的某个主词 `no` |
| 主词 | `derivative: false`，`no` 在本 List 唯一；不得填写非空 `parentNo` |
| 同 List 重复 | 单词去首尾空白后忽略大小写不得重复 |

### 8.2 最小合法示例（两条词条）

```json
{
  "format": "wordsprout-book",
  "schemaVersion": 1,
  "title": "示例词书",
  "author": "示例作者",
  "source": "MinerU 转换稿 · 2027-01-01",
  "lists": [
    {
      "unit": "Unit 1",
      "title": "List 1",
      "entries": [
        { "no": "01", "word": "ambition", "phonetic": "/æmˈbɪʃn/", "meaning": "n.野心;雄心,抱负", "derivative": false },
        { "no": "*", "word": "ambitious", "phonetic": "/æmˈbɪʃəs/", "meaning": "adj.有雄心的,有抱负的", "derivative": true, "parentNo": "01" }
      ]
    }
  ]
}
```

> 示例只用于理解结构。实际词书请始终用脚本从 Markdown 生成，不要手写或手工拼接大 JSON。

### 8.3 错误码（E）与警告码（W）速查

| 码 | 级别 | 含义摘要 |
|---|---|---|
| E01 | 错误 | 文件不可读/超 8 MiB/非 UTF-8 JSON/顶层非对象 |
| E02 | 错误 | `format` 缺失或不是 `wordsprout-book` |
| E03 | 错误 | `schemaVersion` 缺失/非整数/不等于 1 |
| E04/E05 | 错误 | `title` 无效；`author`/`source` 非字符串或超 60 |
| E06/E07/E08/E09 | 错误 | `lists` 结构/数量问题；List/entries 结构或数量问题 |
| E10 | 错误 | 词条不是对象 |
| E11 | 错误 | `no` 无效/重复/派生词不是 `*` |
| E12 | 错误 | `word` 无效或含非法字符 |
| E13 | 错误 | `phonetic` 无效或格式不对 |
| E14 | 错误 | `meaning` 无效 |
| E15 | 错误 | `derivative` 缺失或非布尔 |
| E16 | 错误 | `parentNo` 不符合规则 |
| E17 | 错误 | 同 List 内单词重复 |
| E18 | 错误 | 全书超过 20000 条 |
| W01 | 警告 | 跨 List 重复单词 |
| W02 | 警告 | 缺音标 |
| W03 | 警告 | 释义不含中文 |
| W04 | 警告 | 字段首尾有空白（导入时 trim） |
| W05 | 警告 | 出现规范外未知字段（忽略） |
| W06 | 警告 | 主词编号不是从 01 连续递增 |

完整规则以 [`docs/IMPORT_SPEC.md`](./IMPORT_SPEC.md) 为准。

---

## 9. 用 Skill 自动执行

已把上述流程封装为可复用 Skill：**`wordsprout-wordbook`**

- 工程内保留一份：`E:\WordSprout\skills\wordsprout-wordbook\SKILL.md`
- 已同时安装到本机用户 Skill 目录：`...\.doubao\agent_mode\workspace\.user_skills\wordsprout-wordbook\`

以后只需把 MinerU 导出的 `.md` 交给助手并说“按词芽词书规范处理 / 转成词芽词书”，Skill 会按顺序完成：

1. 读取原稿并确定书名、作者、输出路径；
2. 调用 `mineru_to_wordbook.py` 转换并保存校验报告；
3. 检查报告与转换备注，有错误时定位原稿或修复清洗规则后重跑；
4. 用 `validate_wordbook.py` 复核到 0 错误；
5. 按清单人工复核结构、抽检词条与警告；
6. 汇总交付 JSON、报告、统计与导入步骤（需要时可 adb 推到平板 `Download`）。

Skill 的边界：**只处理词书数据，不修改 App 代码、不向 App 内置词书、不绕过校验器、不编造词条与释义。**

---

## 10. 版本记录

- 2027-01-01：首版详细说明；对应导入规范 v1、词书转换/校验脚本与 `wordsprout-wordbook` Skill。
