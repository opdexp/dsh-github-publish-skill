<div align="center">

# GitHub Publish Skill

**对 DSH 说一句“帮我上传 GitHub”，让 Agent 把对话里做好的项目发布到 GitHub。**

面向 DeepSeek Harness（DSH）的用户级 Agent Skill：从上下文定位项目、做安全预检、整理测试截图、撰写 README，提交源码、创建仓库并推送，最后默认打包发布 GitHub Release 并回下载校验。

<a href="https://github.com/opdexp/dsh-github-publish-skill/releases/tag/v1.0.0"><img alt="version 1.0.0" src="https://img.shields.io/badge/version-1.0.0-0969da?style=flat-square"></a>
<img alt="DSH user skill" src="https://img.shields.io/badge/DSH-user%20skill-4d6bfe?style=flat-square">
<img alt="PowerShell 5.1+" src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=flat-square&logo=powershell&logoColor=white">
<img alt="platform Windows" src="https://img.shields.io/badge/platform-Windows-0078d4?style=flat-square">

**下载安装包：** [dsh-github-publish-skill-v1.0.0.zip](https://github.com/opdexp/dsh-github-publish-skill/releases/download/v1.0.0/dsh-github-publish-skill-v1.0.0.zip)

[安装](#安装) · [功能](#功能) · [使用](#使用) · [工作流程](#工作流程) · [配置与安全](#配置与安全) · [常见问题](#常见问题) · [项目结构](#项目结构)

</div>

> 本项目及本 README 均由 AI 生成；其中 README 根据项目内容与开发过程整理，可能存在疏漏，请以实际代码和运行结果为准。

## 安装

适用于 Windows 上的 DSH Desktop（PowerShell 5.1+）；需要本机安装 Git 与 GitHub CLI（`gh`），并已登录自己的 GitHub 账号。

### 方式一：从 Releases 下载（推荐）

1. 下载 [`dsh-github-publish-skill-v1.0.0.zip`](https://github.com/opdexp/dsh-github-publish-skill/releases/download/v1.0.0/dsh-github-publish-skill-v1.0.0.zip)。
2. 解压后把其中的 `github-publish` 文件夹整体放到用户技能目录 `%USERPROFILE%\.dsh\skills\` 下，最终路径形如 `%USERPROFILE%\.dsh\skills\github-publish\SKILL.md`。
3. DSH 会监视用户技能目录并自动加载新 skill；之后在任意对话里说 **“帮我上传 GitHub”**，或用 `/github-publish` 显式调用。

### 方式二：克隆仓库

```powershell
git clone https://github.com/opdexp/dsh-github-publish-skill.git "$env:USERPROFILE\.dsh\skills\github-publish"
```

如果本机还没安装或登录 GitHub CLI：

```powershell
winget install --id GitHub.cli --exact
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git --hostname github.com
```

授权由你在浏览器中完成；不要把密码或个人访问令牌发到对话里。

## 功能

| 能力 | 说明 |
| --- | --- |
| 从上下文定位项目 | 根据本对话实际创建/修改的文件与用户给出的路径确定项目根目录，不会把包含无关文件的工作区整个上传。 |
| 只读安全预检 | 内置 PowerShell 脚本检查疑似凭据、敏感文件名、大文件与被忽略的构建目录，只报告相对路径、行号和规则名，不回显匹配值。 |
| 整理已有测试截图 | 只收集项目开发和测试过程中真实产生过的截图，必要时复制到 `docs/screenshots/` 并嵌入 README 预览；本来没有就不添加、不补拍。 |
| 自动生成仓库信息 | Agent 根据项目内容自行生成仓库名、仓库描述、提交说明、版本/tag 名与 Release Notes，不需要用户起名或手敲 Git 命令。 |
| 撰写展示型 README | 生成居中标题与标语、真实可信的状态徽章、快速导航、安装与快速开始、功能表、常见问题等；内容只取项目事实，不照抄示例。 |
| 每次上传前确认 | 每次都会先问：是否公开？还有其他要求吗？README 的 AI 生成标识选哪一种？ |
| 区分三种 AI 标识 | 明确区分“项目由 AI 生成”“README 由 AI 生成”“两者均由 AI 生成”，也可选择不加，不擅自扩大范围。 |
| 默认发布 Release | 推送后默认确定版本、准备可分发附件、写发布说明、创建 GitHub Release 并上传附件；不需要再询问是否发布。 |
| 回下载验证 | 重新下载 Release 附件，核对 SHA-256、压缩包条目、README 中的下载链接以及 latest 指针，验证通过才宣布成功。 |
| 已知 TLS 问题处理 | 遇到 Windows Git schannel 的证书吊销检查错误时，只对失败的 Git 命令临时加最小范围的参数重试，不修改全局配置、不关闭完整 TLS 校验。 |

## 使用

在制作项目的同一个对话里直接说：

> 帮我上传 GitHub

或者显式调用：

> /github-publish

Agent 会自己准备仓库名、README、`.gitignore` 和发布计划，然后向你发一条确认提问。**仓库名不由你提供**；如果当前账号已有同名仓库，Agent 会自行选择仍然贴切且可区分的名字。

每次实际上传前都会问：

1. **是否公开？**（Public / Private，必须得到明确回答）
2. **还有其他要求吗？**（例如排除某些文件、README 的侧重点、指定版本号；如果只想要源码仓库，可在这一项里明确说“不要 Release / 只上传源码”）
3. **README 里要不要加 AI 生成标识？** 请四选一：

| 选项 | README 中表达的内容 |
| --- | --- |
| ① | 只标“项目由 AI 生成”，不额外声明 README 的作者属性 |
| ② | 只标“README 由 AI 生成”，不暗示项目本身由 AI 生成 |
| ③ | 两者都标“项目与 README 均由 AI 生成” |
| ④ | 不加任何 AI 生成标识（漏答或含糊时默认不加） |

可以这样回复确认（示例）：

> 公开，没有其他要求，选③

**发布 Release 是默认流程，不再询问。** 确认提问中只会告知打算使用的 tag 和附件类型；如果不需要 Release，必须在“其他要求”里明确说“不要 Release”。成功后 Agent 会返回仓库链接、Release 链接、tag、附件名、大小与 SHA-256，并说明是否使用了 TLS 吊销检查的命令级临时豁免。

## 工作流程

1. **定位项目根目录**：只处理本对话实际制作的那一个项目，识别项目清单/入口/版本信息；有歧义时先问清楚。
2. **只读预检**：运行 `scripts/preflight.ps1`，核对敏感信息、大文件与生成目录。出现真实凭据或阻断项时停止上传并报告位置。
3. **整理测试截图（如有）**：只取本项目真实测试截图，逐张检查隐私与清晰度，复制到约定目录；没有就跳过，不启动应用补拍、不生成占位图。
4. **撰写文本与准备版本**：Agent 自行生成仓库名与一句描述；撰写中文 README、`.gitignore`、Release Notes，并从项目元数据读取版本（如 `Info.json`、`package.json`、`pyproject.toml`、`Cargo.toml` 等）。
5. **确认公开性、其他要求与 AI 标识范围**：等待用户回答；每次上传前重新确认。
6. **本地提交**：核对暂存清单，确保无密钥、无大文件、无依赖/构建产物，提交到 Git（新仓库默认 `main`）。
7. **创建远程仓库并推送**：`gh repo create` 只负责建库并配置 `origin`，再用 `git push` 推送。如果本机 schannel 报 `CRYPT_E_NO_REVOCATION_CHECK` 等吊销检查错误，只对该条命令加：
   ```powershell
   git -c http.sslBackend=schannel -c http.schannelCheckRevoke=false -C '<项目目录>' push -u origin HEAD
   ```
   该临时选项仍验证证书链，只跳过吊销查询，不影响全局 Git 配置。
8. **默认发布 Release**：`gh release create` 创建 tag/Release，把经校验的安装包或文档包作为附件上传；构建产物不提交进 Git 历史。若没有可用构建产物，会尝试按项目已有方式构建；仍无法生成时不伪造安装包，但 Release 仍会创建并在说明中写清原因。
9. **验证与交付**：回下载附件比对 SHA-256 与压缩包内容，确认 latest 指针和 README 下载链接可用，清理自己创建的临时文件，然后交付结果。

## 配置与安全

- **凭据**：GitHub CLI 的 OAuth 凭据由系统密钥环/凭据管理器保存；Agent 不索取密码或 Token。访问令牌通常约 8 小时过期并由 `gh` 自动续期，刷新令牌约 6 个月有效；失效时重新执行一次浏览器设备授权即可。
- **数据边界**：只发布目标项目目录；不整目录上传工作区，不覆盖已有远程仓库，不 `force push`，不改写已有提交历史，不删除用户原文件。
- **默认不公开泄露**：公开或私有必须由用户明确回答，不会默认把仓库设为 Public。
- **不把构建产物写进 Git**：`bin/`、`obj/`、`dist/`、`build/` 等保留在 `.gitignore`；安装包仅作为 Release 附件分发。
- **TLS 错误的例外最小化**：仅对触发错误的那条 Git HTTPS 命令使用 `-c http.sslBackend=schannel -c http.schannelCheckRevoke=false`，不写入全局配置，不使用 `http.sslVerify=false` 或 `GIT_SSL_NO_VERIFY` 完全关闭证书验证。

## 常见问题

### 没有截图会怎样？

不会怎样。技能明确**不会为了上传而截图或补拍**：如果项目开发和测试过程中没有真实截图，README 就不写“界面预览”一节，也不会上传任何占位图或模拟图。

### 我想要只上传源码、不要 Release 呢？

默认会发布 Release。只要在回答“还有其他要求吗”时明确说“不要 Release / 只上传源码 / 不发布安装包”，Agent 就会跳过 Release；不要等它再问一次，因为 Release 默认不询问。

### 项目没有版本号怎么发布？

Agent 会优先从项目元数据或 git tag 找真实版本；完全没有时可用 `v0.1.0` 或日期版本，并在 Release 说明中写明依据。后续更新若同一版本号的 tag 已存在，会选一个未占用的新 tag（如 `v1.2.0-r2`），不会覆盖旧 Release。

### 为什么推送时出现 `CRYPT_E_NO_REVOCATION_CHECK`？

这是 Windows 上 Git for Windows 的 schannel 后端无法完成证书吊销检查，不是 GitHub 登录失效。技能会只对当次 push/ls-remote 命令加两个临时 `-c` 参数重试；如普通推送已成功则无需任何绕过。

### 支持其他平台或 DSH 版本吗？

当前版本针对 Windows + PowerShell 5.1+ 编写并在 DSH 0.3.0-rc.3 上验证。脚本使用 PowerShell，理论上 PowerShell 7 的其他平台可运行部分逻辑，但未在 macOS/Linux 上验证；其他 DSH 版本的技能目录约定也可能不同。

## 项目结构

```text
dsh-github-publish-skill/
├─ SKILL.md                 Agent 执行说明书（skill 主体）
├─ README.md                本文件
├─ VERSION                  版本号：1.0.0
├─ scripts/
│  └─ preflight.ps1         只读项目安全预检脚本
└─ .gitignore               忽略本地发布包等产物
```

发布附件 `dsh-github-publish-skill-v1.0.0.zip` 解压后是可直接放入用户技能目录的 `github-publish/` 文件夹，包含 `SKILL.md`、`README.md`、`VERSION` 与 `scripts/preflight.ps1`。

## 验证与兼容性

- 在 DSH 0.3.0-rc.3 的用户技能目录中加载验证；通过 `/github-publish` 或自然语言触发后会读取最新说明。
- 预检脚本用不含真实凭据的测试夹具自测：能报告 `.env`、GitHub Token 形态、`sk-` API Key 形态、通用赋值中的疑似凭据以及 60 MiB 大文件警告，输出中不包含匹配到的具体值。
- 已在真实 GitHub 仓库发布流程中使用，包括默认 Release 创建与附件回下载 SHA-256 校验；实际可执行范围取决于本机 Git、GitHub CLI、项目构建工具链与网络。

## 许可证

本仓库未附带开源许可证；如需复用、修改或再分发，请先确认授权安排。
