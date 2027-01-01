# 词芽词书导入规范 v1

- 规范版本：v1（2027-01-01）
- 适用对象：词芽（WordSprout）安卓端 / 原生鸿蒙端「导入词书」功能
- 核心原则：**App 只认本规范定义的 `.json` 文件**。PDF、MinerU 导出的 Markdown、Excel 等原始资料，必须先经过外部工具（见第 6 节）处理成规范文件并通过校验，才能导入 App。App 不解析原始文档，也不联网下载词书。

> 详细操作步骤、清洗规则说明、人工复核清单与常见错误排查见 [`WORDBOOK_GUIDE.md`](./WORDBOOK_GUIDE.md)；整套流程已封装为 Skill：`skills/wordsprout-wordbook/`（并安装到本机用户 Skill 目录）。

---

## 1. 文件约定

| 项目 | 要求 |
|---|---|
| 扩展名 | `.json`（建议命名：`书名.wsbook.json`） |
| 编码 | UTF-8；允许带 BOM，读取时自动去除 |
| 大小 | ≤ 8 MiB |
| 顶层结构 | 一个 JSON 对象 |
| 一本词书上限 | 200 个 List；单 List ≤ 300 条词条；全书 ≤ 20000 条词条 |

## 2. 结构示例

```json
{
  "format": "wordsprout-book",
  "schemaVersion": 1,
  "title": "六级英语核心词（刘晓燕·艾宾浩斯）",
  "author": "刘晓燕",
  "source": "MinerU 转换稿 · 2027-01-01 清洗",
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

- `lists` 的数组顺序 = 学习顺序；`entries` 的数组顺序 = 词条展示与学习顺序。
- 连续出现且 `unit` 相同的 List 归为同一章；`unit` 省略或为空时不显示章节名。
- 带 `*` 的派生词（如 `ambition` 下的 `ambitious`）同样占一条词条，用 `derivative: true` + `parentNo` 指向它前面的主词。

## 3. 字段定义

### 3.1 顶层

| 字段 | 类型 | 必填 | 规则 |
|---|---|---|---|
| `format` | string | 是 | 固定为 `wordsprout-book` |
| `schemaVersion` | integer | 是 | 当前只接受 `1` |
| `title` | string | 是 | 1–60 字符，不能全为空白 |
| `author` | string | 否 | ≤ 60 字符，仅展示 |
| `source` | string | 否 | ≤ 60 字符，仅展示（记录来源与处理日期） |
| `lists` | array | 是 | 1–200 个 List |

### 3.2 List

| 字段 | 类型 | 必填 | 规则 |
|---|---|---|---|
| `unit` | string | 否 | ≤ 40 字符 |
| `title` | string | 是 | 1–40 字符，不能全为空白 |
| `entries` | array | 是 | 1–300 条词条 |

### 3.3 词条 entry

| 字段 | 类型 | 必填 | 规则 |
|---|---|---|---|
| `no` | string | 是 | 主词：本 List 内唯一的编号，≤ 8 字符，如 `"01"`；派生词：固定为 `"*"` |
| `word` | string | 是 | ≤ 80 字符；以拉丁字母开头，只允许拉丁字母（含 `é` 等重音字母，范围 U+00C0–U+024F）、空格、`-`、`'`、`’`、`/`、`(`、`)`、`.`；不得含数字、中文、星号 |
| `phonetic` | string | 否 | ≤ 60 字符；有值时必须以 `/` 开头和结尾，形如 `/ˈæm.bɪʃn/`（中间不再含 `/`） |
| `meaning` | string | 是 | 1–300 字符，不能全为空白 |
| `derivative` | boolean | 是 | `true` = 派生词；必须是 JSON 布尔值，不能写字符串 `"false"` |
| `parentNo` | string | 仅派生词 | `derivative: true` 时必填，必须等于本 List 中**排在它前面**的某个主词的 `no`；主词不得填写（省略或 `null`） |

`word` 的合法正则（参考）：

```regex
^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F'’\-/(). ]*$
```

## 4. 校验规则

导入 App 前必须先用 `tools/validate_wordbook.py` 复核（App 内置同一套规则，会再校验一遍）。规则分两级：

### 4.1 错误（E）——任一命中，整份文件拒绝导入，不写入任何数据

| 编号 | 含义 |
|---|---|
| E01 | 文件无法读取、超过 8 MiB、不是合法 UTF-8 JSON，或顶层不是对象 |
| E02 | `format` 缺失或不是 `wordsprout-book` |
| E03 | `schemaVersion` 缺失、不是整数或不等于 1 |
| E04 | `title` 缺失、非字符串、空白或超 60 字符 |
| E05 | `author` / `source` 非字符串或超 60 字符 |
| E06 | `lists` 缺失、非数组、为空或超过 200 个 |
| E07 | List 非对象；或 `unit` 存在但非字符串/超 40 字符 |
| E08 | List 的 `title` 缺失、非字符串、空白或超 40 字符 |
| E09 | `entries` 缺失、非数组、为空或超过 300 条 |
| E10 | 词条不是对象 |
| E11 | `no` 缺失、非字符串、空白或超 8 字符；主词 `no` 在本 List 内重复；派生词 `no` 不是 `"*"` |
| E12 | `word` 缺失、非字符串、空白、超 80 字符或不符合词形规则（如 `council(1)or` 这种带数字的 OCR 残留会被拦下） |
| E13 | `phonetic` 非字符串、超 60 字符，或有值但不符合 `/…/` 格式 |
| E14 | `meaning` 缺失、非字符串、空白或超 300 字符 |
| E15 | `derivative` 缺失或不是布尔值 |
| E16 | `parentNo` 不符合规则：派生词缺 `parentNo`、不是字符串、指向不存在的主词、指向排在其后的主词或指向派生词；主词填写了非空 `parentNo` |
| E17 | 同一个 List 内 `word` 重复（去首尾空白后忽略大小写） |
| E18 | 全书词条总数超过 20000 |

### 4.2 警告（W）——允许导入，App 确认页会列出

| 编号 | 含义 | 处理 |
|---|---|---|
| W01 | 跨 List 出现重复单词（忽略大小写） | 保留 |
| W02 | 缺音标（`phonetic` 省略、`null` 或空串） | 保留 |
| W03 | `meaning` 不含中文（不含 U+4E00–U+9FFF 字符） | 保留 |
| W04 | 字符串字段首尾带多余空白 | 导入时自动 trim |
| W05 | 出现规范外的未知字段 | 忽略 |
| W06 | 主词 `no` 全为纯数字时，不是从 01 起连续递增 | 保留原编号 |

## 5. App 导入行为

1. `设置 → 导入词书` 或 `词书 → 导入词书`，用系统文件选择器选中 `.json` 文件；文件不复制、不联网。
2. 先完整解析、按第 4 节校验：
   - 有错误：弹出错误清单（最多显示前 50 条 + 总数，格式为 `第几个 List · 第几条 · 原因`），**不导入任何数据**；
   - 仅警告：显示确认页（书名、作者、List 数、词条数、主词/派生词数、警告清单），确认后导入。
3. 已存在同名《`title`》词书时，仅提供「覆盖并保留学习进度」或「取消」：按单词（忽略大小写）匹配旧记录并沿用其学习进度，其余旧数据清空后写入新版本。
4. 导入成功后记录导入时间；词书只在本地 SQLite 保存。

## 6. 导入前处理流程（必须）

原始资料（MinerU 导出的 `.md` 等）先在本机处理，再导入：

```powershell
# 1) 转换 + 清洗（内部会自动跑校验；0 错误才写出 JSON）
& "D:\Anaconda\python.exe" E:\WordSprout\tools\mineru_to_wordbook.py `
  "原稿.md" -o "E:\WordSprout\wordbooks\书名.wsbook.json" `
  --title "书名" --author "作者" --report "E:\WordSprout\wordbooks\书名.report.txt"

# 2) 单独复核（可反复执行）
& "D:\Anaconda\python.exe" E:\WordSprout\tools\validate_wordbook.py `
  "E:\WordSprout\wordbooks\书名.wsbook.json"
```

- 转换脚本输出：规范 JSON + 校验报告（`词书 / 结构 / 结论 / 错误清单 / 警告清单`）。退出码：`0` 通过（可带警告），`1` 有错误（不写出 JSON），`2` 用法或读取失败。
- 校验报告里的错误必须回到原稿或清洗规则修掉后重跑，不能带错导入。
- `mineru_to_wordbook.py` 已内置的清洗：只认带「序号 / 单词 / 音标 / 词性及释义」数据行的表；跳过目录、封面、广告与示例打卡表；`(续表)` 并入上一张表；标题缺失时按「主词编号回到 01」切分；`(1)` 视为 OCR 把字母 `l` 读成数字 `1`，改写为 `(l)`（如 `instal(l)`）；音标格混入多个 `/…/` 时合并为 `/p1; p2/`；词条字段去掉首尾与多余空白。

## 7. 版本

- **v1**：初版。`schemaVersion` 只有 `1`；未来不兼容改动会递增版本号，App 遇到不认识的版本直接拒绝并提示升级。
