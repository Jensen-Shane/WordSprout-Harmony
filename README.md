# 词芽（WordSprout）· 原生鸿蒙版

轻量、离线、自用的原生鸿蒙背单词 App，面向华为 Pura 80 Pro（HarmonyOS 7 / API 26），并适配平板与宽屏布局。包名 `com.example.wordsprout`。

与安卓版 [WordSprout](https://github.com/Jensen-Shane/WordSprout) 功能一致，使用 ArkTS / ArkUI 原生开发。

## 功能

- **空库启动**：默认不内置任何词书，不解析原始文档，只导入符合《词书导入规范 v1》的 `.wsbook.json`。
- **今日计划**：围绕词书 List 灵活排程，支持每天 0.5 / 1 / 2 个 List 与目标日期自动排程。
- **新学翻卡**：全屏翻卡看词义，三档自评（认识 / 模糊 / 忘记），忘记自动收录生词本。
- **三模式复习**：支持翻卡、选择、拼写三种复习方式，按简化三档 FSRS 间隔重复调度。
- **生词本与词书**：生词本集中管理（星标 / 手动移出）；词书按 Book → List → 词条层级浏览，可搜索、编辑词条释义与星标。
- **统计**：16 周打卡日历、连续打卡、累计复习与记住率、未来 7 天到期预估、最近 7 天明细、词书进度。
- **英文朗读**：调用鸿蒙 Core Speech Kit 的系统英文语音（Laura），首次使用需下载一次系统英文语音包。支持「自动朗读单词」开关（默认开启，可在设置中关闭）：翻卡与选择题进入新词即读，拼写题提交答案后再读；手动朗读始终可用。
- **本地备份**：支持导出 / 导入 `wordsprout-backup` JSON；导入前校验预览，确认后覆盖恢复；备份格式与安卓版兼容。
- **每日提醒**：默认关闭，可设置提醒时间；通过系统延迟任务（WorkScheduler）与本地通知实现，不联网、不保证准点（由系统统一调度）。
- **原生鸿蒙体验**：HDS 悬浮胶囊标签栏、系统 Symbol 图标、自适应沉浸光感材质、柔光氛围背景；交互动画统一使用 `theme/Motion.ets` 动效令牌，按华为动效规范分档时长与曲线，覆盖标签切换、页面层级转场、弹层、翻卡与答题反馈、按压反馈，并遵循系统过渡动画设置。
- **深浅色与主题色调**：支持跟随系统、手动浅色、手动深色；内置新芽、晴空、暖杏、绯樱、鸢尾、松石六套色调，均可与深浅色自由搭配，切换即时生效并保存在本机。
- **轻量纯净**：无第三方运行时依赖，不申请联网权限，数据只保存在本机。

## 环境与构建

- DevEco Studio 26.0.0 及以上（HarmonyOS 7 / API 26 SDK）
- Stage 模型，单 `entry` 模块

仓库中的 `build-profile.json5` 不包含签名材料。首次在 DevEco Studio 打开工程后，在 **File → Project Structure → Signing Configs** 中登录华为账号并勾选自动签名，即可连接真机运行。调试构建产物位于 `entry/build/default/outputs/default/`，已被 `.gitignore` 忽略。

## 目录结构

- `AppScope/`：应用级配置与图标资源
- `entry/src/main/ets/`：应用源码
  - `pages/`：今日、词书、生词本、统计、设置、学习页与公共组件
  - `data/`：词书导入、数据库、备份编解码、偏好设置
  - `study/`：计划排程、复习调度、日期工具
  - `theme/`：深浅色与六套主题色调的颜色令牌系统、统一动效令牌（`Motion.ets`）
  - `tts/`：系统英文 TTS 封装
  - `reminder/`、`work/`：学习提醒与延迟任务扩展
- `entry/src/main/resources/`：字符串、颜色、图标等资源
- `docs/`：词书导入规范与详细操作指南
- `skills/wordsprout-wordbook/`：词书转换与校验流程 Skill
- `tools/`：MinerU Markdown → `.wsbook.json` 转换与校验脚本

## 词书导入

词芽只接受预先处理并校验过的 `.wsbook.json` 词书，不直接解析 PDF / Markdown。

1. 用 MinerU 将电子书转换为 Markdown。
2. 使用仓库内 `tools/mineru_to_wordbook.py` 生成 `.wsbook.json`，并用 `tools/validate_wordbook.py` 校验。
3. 将词书传到手机，在 App 的「词书 → 导入词书」中选择文件导入。

详细规范见 [docs/IMPORT_SPEC.md](docs/IMPORT_SPEC.md)，完整步骤见 [docs/WORDBOOK_GUIDE.md](docs/WORDBOOK_GUIDE.md)，自动化流程见 [skills/wordsprout-wordbook/SKILL.md](skills/wordsprout-wordbook/SKILL.md)。

## 安装包

[Releases](https://github.com/Jensen-Shane/WordSprout-Harmony/releases) 页面提供未签名 HAP（`WordSprout-Harmony-v1.1.0-unsigned.hap`）。未签名包不能直接安装到真机，请先在 DevEco Studio 中配置自动签名后构建，或使用自己的证书对 HAP 签名后再安装。

## 说明

- 本项目为自用工具，未声明开源协议。
- 提醒依赖系统延迟任务，实际触发时间可能因省电、免打扰或系统调度延后，重要提醒建议同时设置系统闹钟。
