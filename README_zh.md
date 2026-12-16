<div align="center">
  <img src="Resources/AppIcon.webp" alt="Sukiru 图标" width="128" height="128" />
  <h1>Sukiru</h1>
  <p><strong>轻巧、快速的原生 macOS 应用，用来检查和修复编程智能体的技能库</strong></p>

  <p>
    <a href="https://github.com/thedavidweng/sukiru/releases"><img src="https://img.shields.io/github/v/release/thedavidweng/sukiru?color=007AFF&label=%E5%8F%91%E8%A1%8C%E7%89%88%E6%9C%AC&logo=apple" alt="GitHub 发行版本" /></a>
    <a href="https://developer.apple.com/macos/"><img src="https://img.shields.io/badge/macOS-14.0%2B%20Sonoma-black?logo=apple" alt="macOS 14+" /></a>
    <a href="https://www.swift.org"><img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2" /></a>
    <a href="#-安装指南"><img src="https://img.shields.io/badge/Homebrew-thedavidweng%2Ftap-FBB040?logo=homebrew" alt="Homebrew Tap" /></a>
    <a href="PRIVACY.md"><img src="https://img.shields.io/badge/%E9%9A%90%E7%A7%81-%E6%97%A0%E9%81%A5%E6%B5%8B-success" alt="隐私：无遥测" /></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/%E8%AE%B8%E5%8F%AF%E8%AF%81-AGPL--3.0--only-blue" alt="许可证：AGPL-3.0-only" /></a>
  </p>

  <p>
    <a href="README.md"><strong>English</strong></a> •
    <a href="README_zh.md"><strong>简体中文</strong></a> •
    <a href="https://sukiru.blahaj.uk/zh/"><strong>官网</strong></a>
  </p>

  <br />
  <img src="public/screenshot.webp" alt="Sukiru 主窗口界面" width="800" />
</div>

---

**Sukiru** 用来检查和修复编程智能体的技能库。它通过调度两个官方安装器 `npx skills` 和 `gh skill` 来管理技能，自己从不维护任何安装账本。

智能体技能（含有 `SKILL.md` 的目录）由两个官方工具安装，它们各自记账：

- **Vercel `skills`**（`npx skills`）把安装记录写在锁文件里（项目级为 `skills-lock.json`，全局为 `~/.agents/.skill-lock.json`）。
- **GitHub CLI**（`gh skill`）把溯源信息写进每个技能 `SKILL.md` 的 frontmatter（`metadata.github-*`）。
  它还会把每次安装和更新按技能名写入 Vercel 的全局锁文件；Sukiru 能识别这些伴随记录属于 gh，而不是 Vercel 的认领。

两者写入同一批宿主目录，却互不读取对方的账本。受控实验（[冲突矩阵](docs/collision-matrix.md)）表明，这会在不知不觉中造成锁文件哈希过期、同一技能被两边同时记账、副本内容分叉，以及一个工具删掉另一个工具装的技能。手动复制的技能则构成第三类：没有任何安装器能更新或干净地卸载它们。

Sukiru 同时读取两份账本和磁盘上的实际情况，判断每个技能的归属，用通俗的语言解释每个问题，并把每项修复交给拥有该技能的那个工具去执行。

官网：<https://sukiru.blahaj.uk/zh/>

---

## ✨ 核心特性

- 🩺 **健康报告**：问题按可处理的类型归组：过期的锁记录、失效链接、本该是链接却是副本、内容分叉的副本、来源未知的技能，以及归属冲突。健康的布局和长期提示收进「备注」。
- 🛠️ **先排队，一次应用**：像购物车一样在「健康」中把修复加入队列，再一并审阅应用，或直接「全部修复」。每次结算都生成一个命令批次，只需用通俗的说明确认一次，具体命令点一下即可查看。
- ↩️ **安全为先**：每个批次都按「快照 → 执行 → 比对」运行，确认后即可回滚。历史记录按数量、时间和空间上限自动清理（默认 20 个批次、30 天、1 GB，始终保留最近一个），被清理的批次无法再回滚；也可以随时删除或在设置中清除全部。
- 📚 **资源库**：查看每个技能的归属、溯源、固定的版本引用，以及它在各个宿主中的位置。可在链接和副本两种方式之间切换，也可通过管理它的安装器更新或卸载它（或一次全部更新）。全局技能还可以链接到全局技能文件夹与共享目录不同的已安装宿主中，因为安装器命令不会把它部署到那里。通过 GitHub 安装的技能还可以固定到某个版本引用、取消固定，或把本地改动还原为记录的版本。当记录中包含来源时，技能可以转到另一个安装器的账本，移出旧账本和重新安装都是官方 CLI 命令，位于同一个确认并快照的批次中。「检查更新」会向 `gh skill` 查询通过 GitHub 安装的技能是否有新版本，不会改动任何文件。
  详情中的长描述最多显示三行，悬停可查看全文，不会遮挡归属与作用域等信息。
- 🔍 **搜索与安装**：搜索 skills.sh 和 `gh skill search`（在搜索框中选择一个 GitHub 所有者，即可只看其技能），预览 `SKILL.md`，然后用你选定的安装器安装，同样经过「确认 → 快照 → 回滚」流程。「从仓库安装」接受 `owner/repo` 或 GitHub 链接，用所选安装器列出其中的技能，再安装你勾选的那些。通过 Vercel 安装时可以指定目标宿主。
- **统一多选**：资源库、发现、健康问题列表和仓库安装选择器均支持 Shift 连选、Command-点击增减单项。Control-点击打开原生右键菜单。批量操作作用于整组选择；不能应用到所有所选项目的操作不可用。搜索结果可一并加入同一个安装审核批次，资源库支持批量更新、卸载和快速查看。
- 🧭 **收编野技能**：「查找来源」会在 skills.sh 上为手动复制的技能匹配 `SKILL.md` 与本地副本一致的来源，并把交给 `npx skills` 管理的收编加入队列。
- 📴 **没有 CLI 也能用**：即使没装 Node.js 和 `gh`，Sukiru 依然是一个完整的只读健康检查工具。
- 🍎 **原生体验**：纯 Swift、SwiftUI 与 AppKit，只用系统控件，因此会跟随你的外观与辅助功能设置，并在 macOS 26 上呈现 Liquid Glass。支持英文和简体中文。

### 设计原则

- **零账本**：Sukiru 从不写入安装器的记录，账本的变更只通过官方 CLI 完成。只有在没有 CLI 提供的链接管理操作上（删除失效链接、用链接替换副本、把链接转成副本、为宿主补建缺失的全局链接），Sukiru 才直接操作文件，而且总在快照保护之下。
- **按归属路由修复**：没有全局的「后端」设置。归属 `npx skills` 的技能用 `npx skills` 修复，归属 `gh skill` 的技能用 `gh skill` 修复。
- **无后台活动**：不监听文件系统，未经你同意不会下载或更新任何东西。应用只在启动时和你点击「刷新」时展示状态。
- **结果确定**：同样的磁盘状态总是产生同样的报告。
- **数据格式有误只会被报告为问题，绝不会导致崩溃。**

---

## 🚀 安装指南

### 系统要求

- 运行 macOS 14 Sonoma 或更高版本的 Mac，Apple 芯片或 Intel 均可。
- 可选，用于执行更改：
  - [Node.js](https://nodejs.org/en/download)，用于 `npx skills`。
  - [GitHub CLI](https://cli.github.com) 2.90.0 或更高版本，用于 `gh skill`。

Sukiru 会在启动时检测这两个工具，缺少哪个工具，就只停用依赖它的操作。它和终端一样通过登录 shell 的 PATH 查找工具，所以无论 Node.js 来自 Homebrew 还是版本管理器（mise、fnm、nvm、Volta、asdf、nodenv），都无需额外设置。如果你在用版本管理器但还没装 Node.js，「设置 › 安装器」会提示你用它安装，而不是推荐 Homebrew。`skills` CLI 无需安装：只要有 Node.js，你第一次确认需要它的更改时，`npx` 就会下载它，确认窗口会提前说明。Sukiru 从不自行下载或更新它；「设置 › 安装器」也提供「下载」（提前获取）和「更新」（有新版本时）按钮，由你决定。

### pnpm 依赖技能（只读）

Sukiru 根据 pnpm 12.11+（主版本 12）的原生安装记录与实际链接识别依赖技能，
同名但来自不同包的技能分别显示，并保留原始技能名和包限定安装条目名。
支持工作区 importer 的直接依赖及项目内 `skills.dirs` 自定义目录。
「健康」把待批准、已批准、已拒绝和未知的包权限单独展示；权限覆盖整个包，
不等于技能已安装或宿主可用。刷新只重读本地状态，不运行 pnpm，也不维护额外账本。
更新、批准、拒绝和移除请使用 pnpm；全部修复及 CLI `fix` / `clean` 均跳过受保护条目。
真实宿主命名冲突仍会显示。链接存在不代表宿主已加载或能够调用技能；
已验证与未验证的范围见 [pnpm 验证记录](Fixtures/pnpm-12.11.0/README.md)。

### 通过 Homebrew 安装（推荐）

```bash
brew install --cask thedavidweng/tap/sukiru
```

Sukiru 会自行更新：选择 **Sukiru › 检查 Sukiru 更新…**，或在「设置 › 通用」中保持自动检查开启。也可以运行 `brew upgrade --cask sukiru`。

### 手动下载

1. 前往 [GitHub Releases](https://github.com/thedavidweng/sukiru/releases) 下载 `Sukiru-arm64.dmg`（Apple 芯片）或 `Sukiru-x86_64.dmg`（Intel）。每个版本都在 `checksums.txt` 中附有 SHA-256 校验值。
2. 将 **Sukiru.app** 拖拽至 `/Applications`（应用程序）目录。
3. 从启动台或聚焦搜索打开应用。

> [!NOTE]
> 从 v1.5.2 起，正式发行版使用 Developer ID 签名并通过 Apple 公证。

---

## 📖 快速上手

1. 启动 Sukiru，它会自动扫描用户级的技能目录。
2. 如需包含项目级技能，请把项目文件夹添加为项目根目录（**显示 › 添加项目根目录…**、`⇧ ⌘ A`，或在设置中添加）。
3. 打开 **健康**，查看问题及其成因。点击问题旁的修复按钮将其加入队列，再点击 **审阅更改**；或直接点击 **全部修复**。
4. 检查确认面板后确认执行。如需撤销，可在结果页操作，或使用 **修复 › 回滚选中的批次**。

---

## ⌨️ 常用快捷键

| 操作 | 快捷键 |
| :--- | :--- |
| **资源库 / 健康 / 待处理更改 / 快照 / 发现** | `⌘ 1` – `⌘ 5` |
| **刷新** | `⌘ R` |
| **添加项目根目录…** | `⇧ ⌘ A` |
| **快速查看所选技能** | `⌘ Y` |
| **查看所选技能的发现** | `⇧ ⌘ F` |
| **在资源库中显示所选发现对应的技能** | `⇧ ⌘ L` |
| **展开或收起所选发现的证据** | `⇧ ⌘ E` |
| **显示下一个 / 上一个工作区** | `⌥ ⌘ →` / `⌥ ⌘ ←` |
| **运行搜索** | `⌘ K` |
| **安装所选技能…** | `⇧ ⌘ I` |
| **修复选中的发现项…** | `⌥ ⌘ F` |
| **执行批次** | `⌥ ⌘ E` |
| **放弃批次** | `⌥ ⌘ X` |
| **回滚选中的批次** | `⌥ ⌘ B` |
| **设置** | `⌘ ,` |

所有命令也都列在 **显示**、**发现** 和 **修复** 菜单中。

---

## 🛡️ 隐私与系统权限

Sukiru 没有账户、分析或遥测。它读取本地文件，并在你的 Mac 上运行官方 CLI。只有在向 npm registry 查询 `skills` CLI 的最新版本号、在你搜索（skills.sh 搜索 API 和 `gh skill search`）、从 GitHub 预览技能的 `SKILL.md`、为野技能查找来源，或运行需要联网的 CLI 命令时，它才会访问网络。快照和执行记录保存在 `~/Library/Application Support/Sukiru`。

详细说明参见 [PRIVACY.md](PRIVACY.md)。

---

## 💻 命令行工具

应用内置 `sukiru` 命令，Homebrew cask 会将它链接到 PATH。源码环境可以使用 `swift run sukiru`。

```bash
sukiru health                     # 被动检查本地健康状态
sukiru clean --dry-run             # 预览清理类修复
sukiru fix --dry-run               # 预览确定性的一键修复
sukiru fix --yes                   # 审阅后执行
```

默认输出可读文本；`--json` 将结构化数据写入 stdout，诊断写入 stderr。
`health --check` 的退出码为：健康 0、存在问题 1、扫描失败 2。
各命令共用 `--scope user|project|all`、可重复的 `--root PATH` 和 `--host HOST`
（例如 `claude-code`）。安装和插件变更必须选择具体的用户或项目作用域，
`--root` 会替代 `SUKIRU_ROOTS`。

支持市场的宿主各自在插件页面显示自己的市场。Claude Code、Codex、Droid 和
Antigravity 的列表来自各自的宿主目录；Cursor 显示缓存目录，但不据此认定市场已注册
或插件已安装。同名不代表来源相同。市场安装和仓库安装是分别提交到待处理更改中审阅的
操作。Codex 只能从用户范围的市场安装，选择项目专属目录时不会悄悄切换来源。
移除 Claude 市场的最后一处声明可能卸载插件并删除其数据，预览会说明可能的级联影响。

Cursor 插件清单只读取本地状态：显示本地开发插件、缓存内容、格式和组件；缓存不代表
已安装、已启用或已加载。个人市场变更通过已验证帮助接口的 Cursor `agent` 执行，
并要求单独确认外部影响。单插件操作返回 Cursor Customize 或交互式 `/plugin` 的
操作指引。市场刷新记录独立报告实际观察到的目录和内容变化，不把退出码 0 当作
内容已更新的证明。

```bash
sukiru skills list --json
sukiru skills update --all --dry-run
sukiru skills uninstall --all --host claude-code --scope user --dry-run
sukiru skills pin NAME --ref v1 --dry-run
sukiru skills mode NAME --mode link --dry-run
sukiru skills link NAME --host antigravity-cli --dry-run
sukiru skills adopt NAME --installer vercel --source OWNER/REPO --dry-run
sukiru skills migrate NAME --installer github --dry-run
sukiru skills check-updates --json
sukiru search swift --backend github --json
sukiru install OWNER/REPO --skill NAME --installer vercel --scope user --dry-run
sukiru plugins list --json
sukiru plugins health
sukiru plugins capabilities --host claude-code
sukiru plugins install NAME@MARKET --host claude-code --scope user --dry-run
sukiru plugins marketplaces list
sukiru plugins disable-local ~/.config/opencode/plugins/old.ts --host opencode --scope user --dry-run
sukiru plugins disable NAME@MARKET --host claude-code --scope project --root /absolute/project --settings-scope local --dry-run
sukiru storage --json
sukiru snapshots --json
sukiru history prune --json         # apply the retention limits from settings.json
sukiru history clear --yes          # remove all snapshots and records
sukiru rollback --batch ID --dry-run
sukiru rollback --batch ID --yes --preserve /absolute/conflict/path
sukiru capabilities --json
sukiru mcp list --json
sukiru mcp list --match superlogical
sukiru mcp disable --match superlogical
sukiru mcp disable --match superlogical --yes
sukiru mcp remove NAME --host codex --yes --confirm-dangerous
```

`sukiru mcp` 跨所有 Agent 查看和切换 MCP 服务器。`list` 显示每个用户范围服务器
所在的宿主、开关状态、端点、来源和声明它的文件。`disable`、`enable` 和 `remove`
按精确名称、`--match` 对名称或端点的大小写不敏感子串、或两者组合选择服务器，
默认覆盖所有宿主，`--host` 可缩小范围。不加 `--yes` 时只打印计划，不做任何更改。
已处于目标状态的服务器会跳过。每个更改优先使用宿主自己文档化的 CLI，否则使用
文档化的文件编辑。没有单服务器开关的宿主会打印操作指引而不是代为移除。
所有编辑都有快照保护，`sukiru rollback` 可以逐字节恢复文件。

运行 `sukiru storage` 可按 Agent 查看历史文件的磁盘占用。检查范围限于默认目录中的
Claude Code、Droid、Grok 和 OMP 的 JSONL 会话、Droid 轮转日志、Codex 应用日志以及
Devin 会话摘要。Codex 线程由 Codex 自行压缩。数据库和项目文件不在检查范围内。

压缩前先关闭对应的 Agent。例如，运行 `sukiru storage --host droid --compress --confirm-dangerous`
后按提示确认。只有 APFS 上至少 64 KiB、七天内未修改的普通文件才会入选。
Sukiru 跳过打开中的文件、链接和带有不支持的元数据的文件。只有副本占用更少空间且内容逐字节一致时，
才会替换原文件。macOS 读取时自动解压。每次只执行一次，不创建回滚快照。
节省量按文件分配的磁盘块计算，APFS 快照或克隆共享数据时，实际可用空间的变化可能不同。

Antigravity 插件支持覆盖 App 与 CLI 共享的插件、内置插件、项目自动发现、组件、已配置的启用状态和缓存目录。
原生操作通过 `agy`（自 1.4.7 起验证）执行：install、uninstall、enable、disable、list、import、validate 和 link。
启用状态按目录名在各作用域间共享。缓存目录不代表已注册 marketplace，清单也不能证明运行时已加载。
Marketplace 管理、自动更新、MCP 认证和运行时服务仍在 Antigravity Customizations 或 `/plugins` 中处理。

```bash
sukiru plugins list --host antigravity --json
sukiru plugins import gemini --scope user --dry-run
sukiru plugins validate /path/to/plugin --strict --scope user --dry-run
sukiru plugins link NAME --marketplace MARKET --scope user --dry-run
sukiru plugins inspect --host antigravity --scope user --dry-run
sukiru plugins disable --host antigravity --scope user --dry-run -- -123
```

Droid 插件支持覆盖用户、项目和组织三级安装，它们的组件（技能、命令、droid、输出样式、钩子和 MCP 服务器），
以及 Droid 知道的所有 marketplace：用户和项目的 `extraKnownMarketplaces`、组织管理的 marketplace 和已获取的目录。
原生操作通过 `droid plugin`（自 1.1.0 起验证）执行：带 `--scope` 的 install、update、uninstall，以及 marketplace add、update、remove。
Droid 没有启用命令，因此启用和停用会编辑对应作用域 `settings.json` 中的 `enabledPlugins`。
组织插件和 marketplace 只读；Sukiru 会说明 `strictKnownMarketplaces` 和 `strictEnabledPlugins`，执行交给 Droid。

```bash
sukiru plugins list --host droid --json
sukiru plugins marketplaces add Factory-AI/factory-plugins --host droid --scope user --dry-run
sukiru plugins install security-engineer@factory-plugins --host droid --scope user --dry-run
sukiru plugins disable security-engineer@factory-plugins --host droid --scope user --dry-run
```

插件命令接受与 Sukiru 已验证基线主版本相同且不低于基线的宿主版本，执行前仍会检查宿主支持的帮助入口。
Antigravity 的多数操作检查父命令帮助，因为其子命令可能把 `--help` 当作操作目标。`disable-local` 在快照保护下把不兼容的本地插件文件移出宿主的自动发现范围。
对 Claude Code，`--settings-scope local` 配合 `--root` 会改为写入 `.claude/settings.local.json`，
而不是按 `--scope` 处理。未安装 Node 时，`fix` 和 `clean` 会跳过需要 `npx` 的修复。

批量卸载必须指定 `--host`，只移除该宿主自身目录中由 `npx skills` 安装且符合条件的条目。
预览会列出完整命令、将移除的条目、保留的条目及后续处理方法，以及仍会通过其他目录被宿主发现的技能；
`--json` 返回同一计划及命令批次。指定 `--scope project --root /absolute/project` 可针对单个项目。
如果操作还会删除共享副本，执行前会明确告知，并要求 `--confirm-dangerous`。
资料库的 GUI 操作尚待实现，目前可通过 CLI 使用此流程。

`sukiru skills migrate` 把一个技能转到另一个安装器的账本，直接使用已记录的仓库和路径。
目标取决于当前归属：Vercel 账本中的技能改用 `gh skill`，带 GitHub 溯源的技能改用
`npx skills`。转到 `gh skill` 时先执行带危险标记的 `npx skills remove`，因为只有
Vercel CLI 能删除自己的记录，而它按名称删除；随后 `gh skill install` 重建该技能原有的
每个技能文件夹，写入真实副本而不是指向共享副本的链接。转到 `npx skills` 只需一条
`npx skills add`，它的覆盖写入同时抹掉 frontmatter 中的 GitHub 溯源信息。两个方向都是
同一个快照保护的命令批次。记录中缺少目标安装器需要的仓库或路径、目标 CLI 不存在，或技能
已固定版本（Vercel 账本没有固定版本概念）时，会连同原因一起跳过。

通过各层 `--help` 查看更新、卸载、固定/取消固定版本、恢复文件、启用/禁用和市场操作。
搜索、检查更新和能力探测是显式操作；普通 Health 不联网、不启动宿主会话。
`sukiru --generate-completion-script zsh` 生成补全脚本，也支持 bash 和 fish。
发布版的 `--version` 读取应用版本，CLI 与 GUI 使用同一版本号。

所有变更共用 `--dry-run`、`--yes`（`-y`）和 `--confirm-dangerous`。
预演生成精确的命令批次且不写入文件；执行前必须成功创建快照。
未传入 `--yes` 时，终端会询问确认，非交互执行会被拒绝。
**`--yes` 不能代替危险操作确认**，危险批次仍需单独传入 `--confirm-dangerous`。
执行在首个失败处停止，并保留重新扫描、差异和回滚记录。
回滚冲突必须用 `--restore PATH` 或 `--preserve PATH` 明确选择；
不会自动合并，也不会猜测归属或来源。

需要显式计划文件的高级机器接口仍然可用：

```bash
sukiru scan --json
sukiru batch --decisions decisions.json --dry-run --json
sukiru batch --decisions decisions.json --execute --yes --confirm-dangerous --json
sukiru plugins plan --requests requests.json --json
sukiru plugins execute --requests requests.json --yes --confirm-dangerous --json
```

原 `sukiru-cli`、`--format json`、`--reviewed` 和回滚 `--preview` 已替换为新命令及共用选项。
`SUKIRU_HOME` 在所有路径解析中替代 `$HOME`，`SUKIRU_ROOTS` 添加以冒号分隔的项目根目录。
详见 [CONTRIBUTING.md](CONTRIBUTING.md) 和 [钩子高级 CLI 文档](docs/hook-hygiene-cli.md)。

---

## 🧱 从源码构建

### 环境要求

- macOS 14.0+
- Xcode 26+（Swift 6.2）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

### 编译与运行

```bash
git clone https://github.com/thedavidweng/sukiru.git
cd sukiru

swift test                 # 核心库与 CLI 测试
Scripts/build-app.sh       # 生成 Xcode 项目并构建 Sukiru.app
Scripts/run-app.sh         # 运行调试版应用
```

完整的开发流程、质量检查与测试安全规则参见 [CONTRIBUTING.md](CONTRIBUTING.md)。

---

## 📄 文档与参与贡献

- 官网：<https://sukiru.blahaj.uk/zh/>
- 代码与界面中使用的领域术语：[GLOSSARY.md](GLOSSARY.md)
- 架构决策记录：[docs/adr](docs/adr/README.md)
- 两个官方安装器相互影响的实验：[冲突矩阵](docs/collision-matrix.md)
- 贡献指南与质量检查：[CONTRIBUTING.md](CONTRIBUTING.md) 及 [行为准则](CODE_OF_CONDUCT.md)
- 问题反馈与功能建议：[GitHub Issues](https://github.com/thedavidweng/sukiru/issues)
- 安全问题：请按 [SECURITY.md](SECURITY.md) 私下报告，不要公开提交 issue。

以上文档目前均为英文。

### 项目历史

Sukiru 的前身是「Gino」，一个用 Rust/GPUI 重新实现 `skills` CLI 的项目。2026 年 9 月，它被重建为原生 Swift 应用，所有安装器写入都交给官方工具完成（[ADR-0001](docs/adr/0001-pivot-to-zero-ledger-referee.md)）。旧实现保留在 [`archive/rust-gui`](https://github.com/thedavidweng/sukiru/tree/archive/rust-gui) 分支上以供参考。

---

## ⚖️ 许可证

版权所有 © 2026 David Weng。基于 [GNU AGPL v3.0 only](LICENSE) 许可证发布。

各智能体的标志仅用于标识兼容的工具，其权利归各自所有者。来源与许可信息列于 [`App/Resources/AgentIcons-LICENSE.txt`](App/Resources/AgentIcons-LICENSE.txt)。

历史授权与第三方许可见 [LICENSING.md](LICENSING.md)。外部贡献者需签署
[CLA 1.0](CLA.md)：在 PR 回复机器人要求的声明即可，无需额外授权。
贡献者保留版权，并许可 David Weng 将贡献用于商业及闭源版本。
