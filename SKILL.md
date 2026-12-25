---
name: github-publish
description: "当用户说“帮我上传 GitHub / 上传 github / 发布到 GitHub / 把项目分享到 GitHub / 推到 GitHub”，要求把当前对话中做好的项目发到 GitHub、创建仓库并推送、或更新已分享的项目时使用。从上下文定位项目并自动生成仓库名，检查机密与大文件，整理项目过程中已有的测试截图，自行撰写 README，每次上传前询问是否公开、有无其他要求，并详细区分 README 中是否标注“项目由 AI 生成”“README 由 AI 生成”“两者均由 AI 生成”或都不标，然后 Git 提交、创建仓库并推送，默认发布含可分发安装包的 GitHub Release，验证后返回仓库与 Release 链接。"
---

# 把当前项目发布到 GitHub

用户说“帮我上传 GitHub”后，由你直接在**产生这个项目的同一个对话**里完成：

定位项目 → 只读预检 → 整理已有测试截图 → 生成仓库名/描述并撰写 README、`.gitignore` → **每次上传前询问是否公开、有无其他要求、要不要在 README 里加 AI 生成标识及具体属于哪一种（项目由 AI 生成 / README 由 AI 生成 / 两者均由 AI 生成 / 不加）** → 本地提交 → 创建远程仓库 → 推送 → **默认发布带可分发附件的 GitHub Release（不再询问）** → 验证 → 返回仓库与 Release 链接。

仓库名、仓库描述、README、提交说明、版本/tag/附件名与 Release Notes 都由你根据项目内容和对话上下文自己写，**不要让用户给仓库起名，也不要让用户手敲 Git 命令**。每次先问用户的是公开性、其他要求以及 README 的 AI 生成标识范围；**Release 默认直接发布，不再询问要不要发**。

本技能的脚本位置以 `skill` 工具返回的 Base directory 为准，下文用 `<技能目录>` 指代。

## 不可越过的边界

- **只发布本对话实际制作的那一个项目目录。** 会话工作目录可能是 `F:\DSHwork` 这类装着许多无关项目、个人文档和日志的大目录。绝不能对整个工作目录 `git init`、`git add -A` 或上传；必须先根据上下文收敛到具体项目根目录。
- **每次上传前都要先问，得到回答才可创建远程仓库、改可见性或 push。** 首次发布和后续更新都一样；提问必须同时包含三个问题：**是否公开**、**还有其他要求吗**、**要不要在 README 里加上 AI 生成的标识，以及具体是“项目由 AI 生成”“README 由 AI 生成”“两者均由 AI 生成”中的哪一种**（也可以不加）。不要因为自己在提问里写了拟用仓库名就把起名责任推给用户；名字由你定，只需告知。唯一例外是用户在本轮已明确、知情地免除了这次确认；否则一律先问。
- **发布 GitHub Release 是默认动作，不再询问“要不要发布 Release”。** 第 8 步推送成功后，默认继续第 9 步：创建 Release、把经过验证的可分发产物（如安装 zip）作为附件上传、写发布说明并回下载校验。首次发布和后续更新都这样执行，不需要把 Release 列为问题或选项；在确认时只需告知默认流程和拟用 tag/附件，让用户能在“其他要求”里说“不要 Release/只上传源码”即可。只有用户在本轮明确要求不发布 Release 时才跳过；Release 附件绝不提交进 Git 历史。
- **不泄露、不回显机密。** 不在回复、提交说明、README 中复述扫描到的 token、密码、私钥或个人信息；只报文件路径、行号和规则名。不要让用户把密码或 PAT 发到对话里。
- **不破坏已有工作。** 不 `git reset --hard`、不 `git clean`、不删用户文件、不改写已有历史、不 amend 已有提交、不 rebase、不 force push、不覆盖同名远程仓库。遇到分歧、冲突或失败就停下来说明。
- **截图只在本来就有时整理，绝不为了上传补拍。** 不启动应用去截图，不调用截图/浏览器工具摆拍，不生成 UI 模拟图或占位图，不把参考对象（例如用户截图里的示例仓库）的图片当成本项目截图，也不去网上找图充数。项目过程中没有测试截图就不上传截图、README 不写“界面预览”一节。
- **预检是防线不是保证。** 脚本只做模式匹配；仍要结合项目用途判断数据、图片是否适合公开。发现真实机密时不要上传，告诉用户位置并建议撤销/轮换该凭据。
- 需要文件写入、命令执行和联网。如果当前对话没有这些工具或被沙箱拒绝，解释需要切换/授权；不要绕过权限。

## 本机环境提示（2026-12 配置）

- Windows + PowerShell；Git 与 GitHub CLI 已安装，`gh` 登录在系统密钥环中（账号 `opdexp`），Git 全局身份与 GitHub HTTPS 凭据助手已配置。
- 当前 DSH 进程的 PATH 可能还没刷新，直接写 `gh` 可能找不到。GitHub CLI 位于 `C:\Program Files\GitHub CLI\gh.exe`，每次先按下面方式定位。Git 身份与凭据已配置，不必每次重设。
- 用户是中文用户，过程说明与 README 默认用中文。
- **已知本机 Git HTTPS 问题（2026-12-25 实测并验证修复命令）**：直接 `git push`/`git ls-remote` 访问 GitHub 会因 Windows schannel 无法完成证书吊销检查而报 `CRYPT_E_NO_REVOCATION_CHECK (0x80092012)`。按第 8 步的“已知问题”说明，只在失败的 Git HTTPS 命令上加两个命令行 `-c` 参数重试即可，绝不修改全局配置，也绝不关闭完整 TLS 校验。

```powershell
$gh = (Get-Command gh -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $gh) {
  foreach ($p in @(
      (Join-Path $env:ProgramFiles 'GitHub CLI\gh.exe'),
      (Join-Path ${env:ProgramFiles(x86)} 'GitHub CLI\gh.exe'),
      (Join-Path $env:LOCALAPPDATA 'Programs\GitHub CLI\gh.exe')
    )) { if ($p -and (Test-Path -LiteralPath $p)) { $gh = $p; break } }
}
if (-not $gh) { $gh = 'gh' }
& $gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) { throw 'GitHub not authenticated' }
& $gh api user | ConvertFrom-Json | Select-Object login, name, id
```

若未登录或登录失效：不要索要密码或 token。可用持久终端在后台启动
`& $gh auth login --hostname github.com --git-protocol https --web --clipboard`，
一次性代码会进剪贴板；请用户自己打开 https://github.com/login/device 粘贴并点授权（不要把代码打进对话）。用户确认完成后重新运行 `auth status`。若换到缺 Git 身份/凭据助手的机器，用 `gh api user` 的 `login`/`name`/`id` 配置 `user.name` 和 `<id>+<login>@users.noreply.github.com`，并运行 `& $gh auth setup-git --hostname github.com`。

## 第 1 步：从上下文确定项目根目录

回顾本对话里你实际创建/修改的文件、终端命令、用户给出的路径，得到唯一候选目录。优先用用户点名的目录或文件清单；再看会话 cwd 是否恰好是项目根。用只读命令核实：

```powershell
Get-ChildItem -Force -LiteralPath '<candidate>' | Select-Object Mode, Length, Name
```

- 寻找项目标志：`package.json`、`pnpm-workspace.yaml`、`pyproject.toml`、`requirements.txt`、`Cargo.toml`、`go.mod`、`*.csproj`、`*.sln`、`pom.xml`、`build.gradle`、`README*`、入口源码等。
- 如果目录下只是**很多互不相关的子项目**、包含大量个人文件，或找到了多个候选，不要猜。列出你判断的候选并问用户要发布哪一个。
- 如果项目只是某个大仓库里的子目录，先说明它属于更大的 Git 仓库，问用户是要发布整个仓库还是把该子目录拆成独立仓库；不要擅自把上层仓库全部上传。
- 不要把 `.tmp`、缓存、下载、备份目录当项目；除非用户明确要求分享的就是它。

## 第 2 步：检查已有 Git 状态与远端

```powershell
git -C '<root>' rev-parse --show-toplevel 2>$null
git -C '<root>' status --short --branch
git -C '<root>' remote -v
git -C '<root>' log -1 --oneline 2>$null
```

- `rev-parse` 失败：是新项目，稍后用 `git init -b main`。
- 返回的顶层就是 `<root>`：已有本地仓库。保留其历史和当前分支名。若已有 `origin`，确认它指向用户自己的目标 GitHub 仓库后再 `git push`；如果 `origin` 是别人的、无关的仓库或访问不了，停下来问，不要新建成第二个同名仓库，更不要改远端。
- 返回的是 `<root>` 的上层目录：这是别的仓库，先按第 1 步处理。
- 如果已有未提交改动且与本项目无关，列出来并确认是否一起发布；只应提交目标项目内的文件。检查是否有已跟踪的机密文件（`git ls-files` 对照预检），有就先停。

## 第 3 步：只读安全预检（必须实际运行）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File '<技能目录>\scripts\preflight.ps1' -ProjectPath '<root>'
```

脚本只读，输出 JSON：`findings`（规则名、相对路径、行号，**不包含匹配到的值**）、`largeFiles`（字节数，超过 50 MiB 提醒、超过 100 MiB 阻止直接提交）、`generatedDirs`（如 `node_modules`、`dist`、`.venv`）、`fileCount`、`totalBytes`、`contentScanCapped` 等。

处理规则：

- `github-token`、`private-key`、`aws-access-key`、`sk-api-key`、`secret-assignment` 等内容规则命中：不得提交。通常是真机密或模板。请你读上下文/该行附近判断；**不要复制值到回复**。模板占位符、测试 fixture 明确无害时才可放行并记住理由。真实凭据：停止上传，报路径与行号，建议撤销/轮换并从工作文件/历史移除。绝不 `git add -f`。
- 高风险文件名（`.env`、`*.pem`、`*.key`、`id_rsa`、`.npmrc`、`credentials*.json` 等）：一律不提交；在 `.gitignore` 中忽略，保留用户的本地原件，不要删除。`.env.example` 之类示例可以提交，但内容若命中真实 token 仍要处理。
- 超过 100 MiB 的单个文件 GitHub 拒收；50–100 MiB 会警告。不要硬推。请把该文件加入 `.gitignore`（保留本地）或告诉用户可选 Git LFS / GitHub Releases；不要自行安装 LFS 或改历史。
- `generatedDirs` 中的依赖、构建产物、缓存默认不提交，写进 `.gitignore`。`.dsh` 本地运行状态也不要提交。
- 如果脚本报错、`contentScanCapped=true` 或项目明显有脚本没覆盖的二进制/数据/个人文档，自己补查（`Get-ChildItem`、抽样读取）；对不能确认安全的内容先问用户或排除，不要默认上传。
- 有未解决的阻断项时，不要进入创建远程仓库/推送；先把具体文件和选择告诉用户。

## 第 4 步：整理项目过程中已有的测试截图（仅在已有时）

**先判断有没有，再决定要不要有这一节。** 截图的唯一来源是本项目开发/测试过程中真实产生过的图片：

1. 回看对话历史：助手或用户是否生成、保存、展示过本项目的测试截图或界面截图？注意工具结果里的保存路径、DSH 附件路径（如 `C:\Users\xulia\.dsh\attachments\...`）或项目内文件路径。只取**本项目和本对话测试相关**的那些；不要遍历整个附件库、不要拿当前聊天里用户提供的示例仓库截图或参考图。
2. 只读检查项目内是否已有截图/预览图目录（如 `screenshots/`、`docs/`、`assets/`、`images/`、`preview/`、`test-results/`、`playwright-report/` 等适当位置），结合命名、上下文和内容确认它们确实是本项目的测试/效果截图，而不是依赖自带图标、第三方素材或别的项目文件。
3. **如果没有**：直接跳过截图步骤，不创建截图目录、不写截图章节、不生成占位图、不为了 README 更好看而启动应用截图或补拍。这是正常情况，不要向用户暗示必须提供截图。
4. **如果有**：把属于本项目的测试截图一并纳入仓库，即使它们在工作区临时目录/对话附件里而尚未在项目目录中。通常先看项目是否已有约定目录；没有就复制到 `docs/screenshots/`（或 `assets/screenshots/`）。复制时用简短、描述性的 ASCII 文件名（如 `home-light.png`、`settings.png`），已有同名就加序号，不覆盖、不删除原图；文件扩展名保持原格式。不要修改或压缩原图内容，除非只是另存一份脱敏副本并明确告知。
5. **逐张看图和筛查隐私**：用可用的看图方式确认截图内容、主题和是否清晰，再决定标签与摆放顺序。截图不得包含真实 token、密码、私钥、私人聊天、真实邮箱/手机号、他人隐私或无关的个人桌面；有的话不要上传该张（或另做脱敏副本并检查效果），只报文件名和原因。若无法查看图片内容，保守地不把它当展示图。
6. 这些图片属于二进制，预检脚本只提示大小不检查像素；自己确认每张大小合理（>50 MiB 要警惕，>100 MiB 不得直接提交）。整理完图片并补完文档后，**再跑一次预检**，确认新增文件与 README 没有触发敏感规则及大文件限制。

## 第 5 步：由你生成仓库名、描述，并撰写 README、`.gitignore`

### 仓库名（agent 自行决定）

- 根据项目实际内容并参考对话里的用途、名称，由你自己起一个简短、描述性的小写英文 kebab-case 名（仅 `a-z`、`0-9`、`-`，通常 2–4 个词，≤100 字符）；中文项目名先理解含义再意译，不要直接问用户“仓库叫什么”。
- 已有本地仓库且已有 `origin`：沿用原仓库名，不新建、不改名。用户若主动指定名字，则遵从用户。
- 上传前用 `gh repo view "<owner>/<name>"` 检查当前账号下是否已有同名仓库。重名时不要覆盖，也不要把问题抛回给用户：自己选一个仍然贴切、可区分的名字（加更有描述性的词或短后缀）。新项目默认归当前登录账号 `opdexp`，除非用户明确指定组织。
- 在提问里告诉用户你选定的仓库名和一句简介，他若有意见可在“其他要求”里提出。

### 仓库描述与提交说明

- `gh repo create --description` 用一句准确、简洁的中文概括项目（强调它是什么/为谁解决什么），不夸大、不堆关键词。
- 提交说明清楚说明本次提交，例如 `Initial commit: 项目名` 或 `Add project sources, docs and preview screenshots`；后续更新按实际改动写。
- 不要编造内部版本号、发布日期、下载量、平台认证等无法从上下文确认的信息。

### README（必须由你写，做成能直接展示的项目门面）

- 无论原来有没有 README，都由你产出/完善一份准确、完整的中文 README：没有就新建；已有有效内容要保留并在此基础上整理、补全，不整篇抹掉用户原有说明。介绍本次上传的项目，而不是照抄本文档或示例仓库文案。
- **排版风格参考用户认可的示例（截图中的“映间 MARGIN”仓库）**：开篇居中主标题 + 一句话强定位标语，紧接着 1–3 行说明它是什么；如果项目确有图标，可引用真实图标；提供指向 README 内真实小节的快速导航。**保留简介徽标（badges）**：在主标题/简介附近放一组简洁的状态徽章（如 shields.io 或等价 Markdown 徽章），内容必须真实可验证，例如实际使用的语言/框架、确实存在的 LICENSE、真实可用的版本号或发布链接；不要伪造 release、下载量、构建通过状态或平台兼容性徽章，没有依据就不放对应徽章。数量适度、风格统一，与参考图一样起到快速概览作用，但不要为了凑徽章编造信息。因项目而异，简单小工具不必硬塞所有元素。
- **下载入口与 Release 对应（默认发布 Release 时）**：在顶部简介附近和“安装/下载”章节给出清晰可用的 GitHub Releases/附件链接（如 `https://github.com/<owner>/<name>/releases/latest` 或对应 tag/附件的下载地址），版本号、文件名、tag 与第 9 步实际发布的内容一致；发布后复核链接不是 404。README 中写“源码构建”或“从 Releases 下载预构建安装包”时必须与实际分发方式一致；不要写着仅源码却已发布附件却不说明，也不要链接到尚未计划的 Release。若用户明确不要 Release，就不要写任何不存在的下载链接/Release 徽章。
- **AI 生成标识（问清范围，严格按用户当次选择如实标注）**：这是独立于状态徽章的 README 标注，不是默认必加项，也不是绝对不能加。**必须详细区分标识陈述的对象，不能笼统用“AI 生成”一词把三件事混为一谈，也不能未经选择就把范围扩大。** 共四种选择：
  - **① 只标“项目由 AI 生成”**：只陈述项目本身的代码/功能/资产等由 AI 生成，不额外对 README 的作者属性作声明。示例：`> 本项目由 AI 生成。`
  - **② 只标“README 由 AI 生成”**：只陈述这份文档由 AI 根据项目内容与开发过程整理，不暗示项目本身也由 AI 生成。示例：`> 本 README 由 AI 根据项目内容与开发过程生成，可能存在疏漏，请以实际代码和运行结果为准。`
  - **③ 标“项目与 README 均由 AI 生成”**：两者都明确说明。示例：`> 本项目及本 README 均由 AI 生成；其中 README 根据项目内容与开发过程整理，可能存在疏漏，请以实际代码和运行结果为准。`
  - **④ 不加**：不写任何 AI 生成相关的文字、区块或徽章。
  选 ① 就只写项目，不得擅自扩写成“README 也由 AI 生成”；选 ② 就只写 README，不得擅自扩写成“项目由 AI 生成”；只有选 ③ 才能写两者均由 AI 生成。放在标题/简介附近或文末显眼但克制的位置，用普通文字写清楚即可。若用户喜欢徽章形式，可使用与所选范围严格对应的简洁静态徽章（如 `project: AI-generated`、`README: AI-generated`、`project & README: AI-generated`），不能把单一范围的徽章用于另一范围；不要伪造第三方认证或平台官方标记。只有用户明确选择 ①/②/③ 才添加；说“不用/不加/没必要”或漏答、含糊时默认不加，绝不擅自替用户选择或升级范围。若之前由我们加过而这次选择不同，只替换或移除我们添加的那段标注，不改用户原有内容。标注必须与事实和用户选择一致，用户选定的范围就是唯一依据。
- 按内容选择并写实以下章节：`界面预览`/`效果预览`（仅当第 4 步找到了真实测试截图）、`快速开始`/`安装`、`功能特性`、`使用方法`/`配置说明`、`常见问题`或`已知限制`、`隐私与数据`（如适用）、`项目结构`、`开发与测试`（仅写上下文里确实用过的命令）、`许可证`（仅当仓库确有许可证时）。README 末尾可注明数据/隐私边界和第三方服务（如果有），但不得编造。
- 每一条功能、依赖、命令、路径、快捷键、截图说明都必须来自项目实际文件或对话中已验证的事实；不确定就删掉或列为“未验证”，不要写出能跑但实际不能用的说明。项目简单就写得简洁，项目丰富就写清快速开始、功能表和注意事项，不要为了长度注水。
- **把已有测试截图作为参考图放进 README**：在“界面预览/效果预览”（或同类标题）下用 Markdown 相对路径引用刚整理好的真实截图，如 `![首页界面](docs/screenshots/home.png)`；两张并排可用居中对齐的 Markdown 表格，三张及以上可按功能分组或把次要图折叠在 `<details>` 里，文末可注明“截图来自开发/测试过程，实际界面以当前版本为准”。图片 alt 文案按真实画面写（例如浅色首页、设置页），不要瞎标，也不要给不存在的截图或外部图片占位。若没有真实截图，本章节和任何占位图都不存在。
- 标题层级清楚、段落简洁，链接用仓库内的真实相对路径。写完后自查 Markdown 语法、图片路径是否实际存在、锚点是否对应标题。不要把个人令牌、真实私人信息、绝对本地路径（如 `C:\Users\...`）写进 README。

### `.gitignore`

- 按项目生态补齐，宁缺毋滥。通常应含真实环境文件（`.env`、`.env.*`，用 `!.env.example` 保留模板）、依赖/构建/缓存目录、日志、本地数据库或导出、`.dsh/` 等。已有文件则追加缺少的规则，不覆盖原规则。被忽略的本地文件不要删。
- 截图是你特意要提交的项目资产：确认 `.gitignore` 不会忽略 `docs/screenshots/` 等目标目录；但不要把依赖/测试报告里的大量截图或临时文件一并带进去。
- 不要在发布任务里顺手改业务代码；发现小问题可以说明，但不影响上传。不要擅自加开源许可证，除非用户已明确要求或仓库本来就有。

## 第 6 步：每次上传前，先问用户（强制）

在**创建远程仓库、修改已有仓库可见性、或 push 任何提交之前**，必须先向用户发一条简短的确认提问，每次上传都要问，首次和后续更新都不省略。提问大意：

> 我已把 `opdexp/<你自动生成的仓库名>` 准备好：它大概是这样一个项目……**是否公开？还有其他要求吗？另外，README 里要不要加 AI 生成标识？如果要加，请明确选一种：① 只标“项目由 AI 生成”；② 只标“README 由 AI 生成”；③ 两者都标“项目与 README 均由 AI 生成”；④ 不加。** 这几种含义不同，请告诉我你要哪一种。
>
> 另按默认发布流程，本次推送后我会同时创建 GitHub Release（拟用 tag `vX.Y.Z`，发布说明和可分发安装包会一并上传，不再单独询问；如不需要 Release 或只上传源码，请在“其他要求”里说明）。
>
> （“其他要求”可以是私有、要排除/补充哪些文件、README 重点、指定版本号或明确“不要 Release”。若没有特别要求，可回复“公开/私有，没有其他要求，不加标识”，或“公开/私有，没有其他要求，选①/②/③”。）

- 必须明确问到 **“是否公开”**、**“还有其他要求吗”**、**“README 里要不要加 AI 生成标识，加的话属于①项目由 AI 生成、②README 由 AI 生成、③两者均由 AI 生成、④不加 中的哪一种”**，并等待用户回答后再进行任何远程写操作。不要用“默认公开”代替回答，不要先 push 再问，也不要一次对话里之前问过就永久有效——每次上传前重新问。
- 在提问里顺带**告知**默认会发布 Release（可写拟用 tag 和附件类型），但**不要问“要不要发布 Release”，也不要把 Release 当成待选问题**。只有用户在回答的“其他要求”中明确说“不要 Release / 只上传源码 / 不发布安装包”时才关闭默认发布；用户没提就默认开启并继续。若用户想指定版本号/tag 或附件名，按“其他要求”处理。
- AI 标识的处理：提问时四种选项要写全并说明它们含义不同，不能只问一句“要不要加 AI 标识”而不让用户区分范围。用户明确选 ①/②/③ 才按所选范围原样写标识；若用户只笼统说“加吧/可以加”而没有说明是哪一种，先简短追问“是只标项目、只标 README，还是两者都标？”再执行，绝不默认扩成“两者均”。用户说“不用/不加/没必要”、漏答这一项或回答含糊且未补充选择时，按“不加”处理，不必为这一项卡住上传；但不得擅自添加，也不要因为觉得透明就替用户做主。确认时把对方选择和公开性一起复述，例如“公开，无其他要求，标识选②只标 README 由 AI 生成”。
- 如果这是更新**已有仓库**：在问题里一并说明将推送到哪个仓库、它当前是 Public 还是 Private，并问本次是否仍公开、有无其他要求。用户没明确要求不要更改原有可见性；若用户要求改变，先提醒可见性变化影响并取得明确确认后再用 `gh repo edit <repo> --visibility ...` 等安全方式处理，不重建仓库。
- 用户回答后按此确定：明确说“公开/Public/可以公开” → Public；明确说“不公开/私有/Private” → Private。回答模糊（例如只说“随便”）时先澄清公开性，不要猜。不要额外再问仓库名——名字已由你决定；只有用户主动在“其他要求”里指定改名时才遵从。
- 把用户的其他要求真正落实到 README、文件清单、提交或仓库设置，再继续。若要求涉及上传真实密钥、伪造截图/数据、覆盖他人仓库等越过安全边界的事，拒绝该部分并说明。
- 若用户在回答里说“没有其他要求”，正常继续；不要重复确认同一个问题。

## 第 7 步：本地提交

新仓库先 `git -C '<root>' init -b main`。在整理完截图和文档、完成第二次预检后：

```powershell
git -C '<root>' add -A -- .
git -C '<root>' status --short
git -C '<root>' diff --cached --stat
git -C '<root>' diff --cached --name-only
```

- 核对暂存清单：没有 `.env`、私钥、token 文件、大文件、生成的依赖/构建目录或项目外文件；`docs/screenshots/` 等真实测试截图和 README 引用一致。若暂存了不该上传的，用 `git -C '<root>' restore --staged -- <file>` 取消暂存，保留工作区文件；不要直接提交。
- 如有真实机密已经进入历史或已被跟踪，停止并说明需要清理历史；不要推上去。
- 用 `git -C '<root>' commit -m "<清晰说明>"` 提交（例如 `Initial commit: <name>`；更新已有仓库按实际改动写）。已有多个历史提交保留，不要压缩或改历史。
- 若没有任何可提交改动且仓库已有提交，可继续检查远端；若仓库为空且无文件，说明没有可发布的内容。

## 第 8 步：创建远程仓库并推送（已获得用户回答之后）

先确认目标存在性（若第 5 步查过重名，此时再看一眼；已存在就按重名规则换一个自己生成的名字，或由用户明确指向已有仓库走“已有远端”分支）：

```powershell
& $gh repo view "<owner>/<name>" 2>$null   # 退出码 0 表示已存在
```

**新仓库（没有 `origin`，本地已提交）：**

```powershell
& $gh repo create "<owner>/<name>" --source '<root>' --remote origin --<public|private> --description "<一句准确描述>"
```

（`--<public|private>` 实际传 `--public` 或 `--private`，只传用户确认过的那一个；只有用户明确说公开才用 Public。）个人账号可只写 `<name>`。不要加 `--add-readme`，**也不要加 `--push`**：把创建远程和推送分开，创建成功后用下面统一的推送步骤，这样遇到本机 TLS 吊销检查问题时可以只对 push 做命令级重试，而不会让 `gh` 内部的 push 失败后留下“仓库已建但不知怎么办”的状态。`gh repo create` 成功后会配置好 origin。若 `gh repo create` 本身报错，按名字/权限/网络检查，不要先重复创建。

**推送（新建仓库成功之后，或已有 `origin` 的更新，都走这里）：**

```powershell
git -C '<root>' remote get-url origin
git -C '<root>' push -u origin HEAD
```

仅在 origin 确属用户本次要更新的仓库时才推送；若上游有他人提交导致 non-fast-forward，停下说明，不 `--force`。如果 push 报下面这类本机证书吊销检查错误，按紧随其后的专用命令重试。

### 本机已知问题：Git HTTPS 证书吊销检查失败（实测）

本机 Git for Windows 的 schannel 后端访问 GitHub 时无法完成证书吊销检查。**这是本机 Git 的 TLS 吊销检查问题，不是 GitHub 登录失效，也不是仓库/分支冲突。** 实测报错包含 `schannel: next InitializeSecurityContext failed: CRYPT_E_NO_REVOCATION_CHECK (0x80092012)`；同类症状还可能出现 `CRYPT_E_REVOCATION_OFFLINE`、`The revocation function was unable to check revocation for the certificate` 或 `unable to get certificate CRL`。

确认失败原因属于这类吊销检查后，只对**这一次 Git HTTPS 命令**用两个命令行 `-c` 临时关闭吊销检查（证书链仍然校验，只跳过 CRL/OCSP 查询），重试同一次推送：

```powershell
git -c http.sslBackend=schannel -c http.schannelCheckRevoke=false -C '<root>' push -u origin HEAD
```

- **本机实测两个 `-c` 必须同时给**：只写 `-c http.schannelCheckRevoke=false` 仍报同错；加上 `-c http.sslBackend=schannel` 后才成功。值用 `false`，不要用数字 `0`。普通 push 若成功则无需任何绕过参数。
- 这是**单条命令**的临时选项，绝不能写入 `--global` 或仓库配置。**不要用 `http.sslVerify=false`、`GIT_SSL_NO_VERIFY` 等完全关闭 TLS 证书验证的做法**，那会使连接可被中间人攻击。只允许“显式 schannel + 关闭吊销检查”这个已验证的最小例外；用了就在最终汇报中说明：仅本次推送加了该临时参数、全局 Git 配置未改、证书链仍验证。
- 不要因为此错误去重新登录、改 token、force push 或跳过 Git hooks。若失败信息不是吊销检查（例如认证失败、权限不足、non-fast-forward、网络断连），按真实原因处理，不要套用这个 TLS 例外。
- 后续的 `git ls-remote origin HEAD` 等 Git HTTPS 只读命令若报同类错误，也可只对该条命令加同样两个 `-c`；`gh` 命令走独立 TLS，不受此问题影响。
- 如果远程仓库已经建立但 push 失败（例如历史版本用了 `gh repo create --push`，或已手动建库）：先用 `& $gh repo view "<owner>/<name>"` 和 `git -C '<root>' remote -v` 确认仓库与 origin 已存在，然后直接重试上面的 push 命令，**不要再次运行 `gh repo create`**，也不要删除重建仓库。

## 第 9 步：发布 GitHub Release（默认执行，不再询问）

**默认开启。** 只要第 8 步已成功推送，且用户没有在本轮明确说“不要 Release / 只上传源码 / 不发布安装包”，就必须继续完成本步。不要问“要不要发布 Release”，不要因为项目小、已有源码推送或没看见现成 zip 就跳过。确认问题时已告知默认流程，用户可在“其他要求”里否决。Release 是把可安装产物交给只想使用、不想自己编译的用户的正规渠道，和 Git 源码推送互为补充。

### 9.1 确定版本号、tag 与目标提交

- **从项目真实元数据取版本号**：如 `Info.json`、`package.json`、`pyproject.toml`、`Cargo.toml`、`*.csproj`、`CHANGELOG*`、README 版本、已有 git tag。必须与项目当前版本一致，优先使用项目 manifest 中的版本；上下文或用户指定的版本优先遵从。绝不编造与代码矛盾的数字。若完全没有版本信息，可用首个发行版 `v0.1.0` 或日期版 `vYYYY.MM.DD`，并在 Release notes/汇报中说明依据。
- tag 默认 `v<version>`（`version` 已以 `v` 开头就不重复加）；Release 标题为 `<项目名> <tag>`，如 `Auto Level Picker v1.2.0`。预发布（`alpha`/`beta`/`rc` 等）加 `--prerelease` 且不加 `--latest`。
- 发布前检查远程是否已有同名 tag/Release：`& $gh release view <tag> --repo "<owner>/<name>"`（成功即已存在）；也可用 `gh api "repos/<owner>/<name>/tags"`。**已存在时绝不能覆盖、移动或删除已有 tag/Release，也不能把不同内容的同名附件 clobber 上去。** 后续更新若版本号没变，自己选一个未占用且清楚的 tag（如 `v<version>-r2`、`v<version>-<YYYYMMDD>`），在 notes 中写明是再次发布/快照；如果 manifest 已升级到新版本就直接用新版本。不要为了造新 tag 擅自修改源码版本号。
- `--target` 用刚推送的远程 HEAD 的完整 SHA（`git -C '<root>' rev-parse HEAD`，并与 `gh api repos/<owner>/<name>/commits/main --jq .sha` 核对），保证 Release 指向本次提交而不是旧提交。不要用 `--draft`；完成上传校验后再算发布完成。

### 9.2 准备并验证可分发附件（不提交进 Git）

- **先找本项目已有的构建产物**：对话中刚生成的、`dist/`、`release/`、`artifacts/`、`out/`、打包记录等。必须确认它属于当前版本和当前源码：版本号匹配、生成时间晚于最后代码修改、内容与 README 安装说明一致。旧版本、上次留下的陈旧包（比如二进制是新的但包内 README 还是旧的，或反过来）不能直接上传；若只是文档更新，则把当前 README 更新进包内并重新打包，**保持已验证的二进制文件逐字节不变**（比较哈希）；若代码已变而产物未重建，按下一项重新构建。
- **没有可用产物就构建**：使用项目已有且可信的构建/打包命令（如 `build.ps1 -GameDir ...`、`npm run build`、`dotnet publish`、`python -m build` 等，只认项目 README/构建脚本/本对话中验证过的方式）。允许为发布生成被 `.gitignore` 的构建输出，不要改业务源码功能。缺少工具链、依赖或构建失败时，不伪造安装包、不把失败产物挂上去；仍创建一个带准确发布说明的 Release（GitHub 会自动提供 Source code zip/tar.gz），并在 notes 与汇报里明确“未附自定义构建包及原因”。
- **不要上传进 Git 历史**：`bin/`、`obj/`、`dist/`、`build/` 等仍留在 `.gitignore`；安装包只作为 Release asset。若为了打包更新了根 README，记得 `git add README.md` 提交并推送（用第 7、8 步方式），再发布 Release；本地被忽略的产物更新不需要也不能 `git add -f`。
- **检查附件本身**：解压/列出 zip 条目，确认只有该版本需要的文件、顶层目录符合安装步骤、版本号正确、没有 `.env`/密钥/用户配置（`Settings.xml`）、日志、`*.cache`、个人数据、游戏本体/受版权保护的程序集或无关大文件。例如 UMM 模组的可安装 zip 应包含 `AutoLevelPicker\AutoLevelPicker.dll`、`Info.json`、`README.md` 等，而不是把 `bin/`/`obj/`/源码全部塞进去；文档型项目可以是文档打包或只依赖 GitHub 自动源码归档。大小合理（GitHub Release 单资产上限约 2 GB；特别大先告知用户）。不要删除用户的本地原件，操作副本或重新生成同名包前保留哈希核对。
- 附件名清晰、ASCII、无空格，含项目和版本（如 `ProjectName-v1.2.0.zip`；沿用项目已有稳定命名，如 `AutoLevelPicker-1.2.0.zip`），README 安装章节写实际文件名。上传前计算并记录 `SHA-256`：`(Get-FileHash -Algorithm SHA256 -LiteralPath '<asset>').Hash`。

### 9.3 写 Release Notes 并发布

在临时 Markdown 文件（UTF-8，如 `F:\DSHwork\.tmp-<project>-release-notes.md`，用完清理）里写**中文、真实**的发布说明，建议结构参考已有 Release：

- 项目名 + 版本一句话简介；
- **亮点/本次变化**：来自 README 与对话中已验证事实，不夸大未测功能，不把计划写成已完成；
- **安装/使用**：明确下载哪个附件、如何解压到目标目录、如何确认加载/版本；
- **兼容性与验证**：真实测试过的平台/版本；未验证范围说明；
- **附件校验**：列出上传的资产文件名和 SHA-256，让用户可核对。

不要把 token、私密路径或用户隐私写进 notes。示例命令（`$gh` 同前，直接执行，不再询问）：

```powershell
$tag = 'v1.2.0'                      # 按 9.1 推导，不得与已有 tag 冲突
$sha = (git -C '<root>' rev-parse HEAD).Trim()
& $gh release create $tag '<asset-path>' --repo '<owner>/<name>' --target $sha --title '<项目名> v1.2.0' --notes-file '<notes.md>' --latest
```

- 稳定版用 `--latest` 标为 Latest；预发布版用 `--prerelease`（不加 `--latest`）。无自定义附件时去掉资产路径参数仍要创建 Release。
- 失败处理：`gh release create` 返回非零时看错误——若 `tag_name already exists` 或 release 已存在，绝不覆盖/移动 tag，回到 9.1 选新 tag 或确认是否上次已部分完成；若仓库已建好 Release 但附件上传失败，用 `& $gh release upload $tag '<asset>' --repo '<owner>/<name>'` 补传；只有在**本次刚创建且确认是我们自己的** Release 上同名同内容资产需要重传时，才可在该 release 范围内处理，不能用 `--clobber` 覆盖不明来源/不同版本附件。
- `gh release` 走 GitHub API，不受前述 Git schannel 吊销检查错误影响，无需 TLS 绕过参数。

### 9.4 回下载验证（必须）

```powershell
& $gh release view $tag --repo '<owner>/<name>' --json name,tagName,isDraft,isPrerelease,assets,url
& $gh api "repos/<owner>/<name>/releases/latest" --jq .tag_name
& $gh release download $tag --repo '<owner>/<name>' --pattern '<asset-name>' --dir '<新建的临时目录>'
Get-FileHash -Algorithm SHA256 -LiteralPath '<临时目录>\<asset-name>'
```

- 确认 Release 已发布（`isDraft=false`）、tag/目标提交正确；`assets` 里有预期附件名和合理大小；`releases/latest` 返回本次 tag（若本次标了 latest）。GitHub 资产的 `digest`（若返回）应等于本地 SHA-256。
- 把附件重新下载到临时目录，计算 SHA-256 必须与上传前本地文件一致（完整匹配），并打开下载的 zip 检查条目/版本/README 是当前版本；确认 `gh release download` 与 `gh api` 能看到。验证后清理自己创建的临时下载目录和 notes 临时文件，不删用户的本地构建原件。
- 复查远程 README 的 Release 链接/文件名与实际上传资产一致、下载 URL 可访问（如 `gh api repos/<owner>/<name>/readme -H "Accept: application/vnd.github.raw+json"` 检查文本，或直接 HEAD 请求/`gh release download` 成功）。如果发布前写的链接在发布后才生效，这一步要确认不再是 404。
- 只有以上验证通过才能向用户宣布 Release 发布成功；如实汇报 tag、附件名、大小、SHA-256、Release URL。不要把“已执行命令”当作“已验证成功”。

## 第 10 步：验证并交付

```powershell
& $gh repo view "<owner>/<name>" --json url,visibility,defaultBranchRef
git -C '<root>' rev-parse HEAD
git -C '<root>' ls-remote origin HEAD
```

若 `git ls-remote origin HEAD` 也报步骤 8 的 `CRYPT_E_NO_REVOCATION_CHECK`，只用命令级参数重试这一条：`git -c http.sslBackend=schannel -c http.schannelCheckRevoke=false -C '<root>' ls-remote origin HEAD`。确认远程 HEAD 与本地 HEAD 的提交号一致、仓库可访问。成功后用中文简短汇报：

- 可点击的仓库地址 `https://github.com/<owner>/<name>`；
- 用户确认的 Public / Private 状态；
- 分支、短提交号、上传概况（文件数/主要目录；README 是否为本次新写或整理、`.gitignore` 是否生成或更新）；
- **GitHub Release 结果（默认必有）**：可点击的 Release 链接 `https://github.com/<owner>/<name>/releases/tag/<tag>`、tag 名、是否 Latest/预发布、附件文件名与大小、SHA-256（说明已回下载校验一致）、Release notes 的简要内容；若用户明确要求不发 Release，说明已按要求跳过；若默认发布因构建或上传失败未完成，如实说明失败步骤与当前状态，不能悄悄略过。
- README 的 AI 生成标识按用户本次选择属于哪一种（①项目由 AI 生成 / ②README 由 AI 生成 / ③两者均由 AI 生成 / ④未添加），加了就说位置与形式，未加就说明未添加；
- 本次采用了哪些已有测试截图作为参考图、放在 README 的哪个预览章节（如果本来没有截图，就说明没有截图可整理，未添加截图，不要显得像缺失）；
- 如果本次推送/校验使用了证书吊销检查的临时豁免，如实说明“仅对该次 Git 命令加了 `-c http.sslBackend=schannel -c http.schannelCheckRevoke=false`，未修改全局配置，证书链仍验证”；没有用到则不必提。
- 有哪些文件因敏感或过大被排除（只列路径，不列值），以及是否仍需用户处理（如轮换泄漏的密钥）。
- 绝不在最终回复中包含任何 token、密码或扫描命中的具体值。若失败，说明停在哪一步、已产生的本地提交或远程空仓库状态，以及下一步选项。

## 后续更新

同一项目再来更新时仍加载本技能：定位原项目 → 看 `git remote -v` 确认既有 origin → 预检改动 → 整理本次对话新增的测试截图（没有就不加）→ 按需更新 README（新功能/新截图同步，保持准确；有 Release 时下载入口同步到新版）→ **再次按第 6 步向用户提问“是否公开？还有其他要求吗？README 里的 AI 生成标识本次要怎么处理：①只标项目由 AI 生成、②只标 README 由 AI 生成、③两者都标、④不加？”并等回答（同时告知本次默认仍会发布 Release）** → `git add`/`commit` → `git push` → **默认按第 9 步准备新版本附件并发布新的 Release（不询问）** → 回下载验证 → 报告新提交、Release 链接与附件校验。不要每次新建仓库，也不要沿用上次的确认不重新询问；AI 标识按当次选择处理，若从某一种改成另一种就替换我们之前添加的对应文字/徽章，若选④就只移除我们加的标注，不动用户原文。更新时若沿用同一版本号导致 tag/Release 已存在，绝不能覆盖旧 Release：按 9.1 选一个未占用的新 tag（或使用已升级的版本号）再发布本次的新 Release；只有用户当次明确说“不要 Release”才跳过。若本次只改了文档/README，也默认发布新 Release（更新包内文档并重新打包，不动已验证二进制）。若上次仅建立了源码仓库而还没有 Release，本次按默认补齐即可。
