# 单机炉石工坊版 1.1

一套给 SoloStone 0.8.1 用的非官方单人补丁。可以在乱斗里给自己和对手分别组牌，也可以保留原规则，让电脑按四档难度出牌。

**[下载 1.1 补丁](https://github.com/amorzx2/SoloStone-Workshop/releases/tag/v1.1)** · [作者与来源](CREDITS.md) · [许可](LICENSE)

发布包内只有工坊源码差异、构建与安装脚本、校验清单和许可说明。**不含游戏本体、预编译插件、卡牌资源包或存档。** 需要已有的兼容离线环境。首次构建会从本机读取客户端数据，在本地生成插件、牌表和启动器。

## 开始之前

- 使用 64 位 Windows、[PowerShell 7.4 或更高版本](https://github.com/PowerShell/PowerShell/releases)、[Python 3.10 或更高版本](https://www.python.org/downloads/windows/) 和 .NET Framework 4.8。本机测试用 PowerShell 7.7 和 Python 3.12，无需 pip 安装第三方库。
- 自备有权使用的客户端，并已通过 [SoloStone](https://github.com/KeyStarr/SoloStone) 0.8.1 建立**独立离线副本**。先在原启动器中启用 AppContainer 隔离，确认能正常进入游戏，再关闭游戏和启动器。
- 只适配本次核对过的 37.0.0 客户端文件。程序会校验客户端程序集、卡牌库、编译依赖及原版插件指纹。即使版本号相似，文件不匹配也会停止。请保留已有的改版，不要强行覆盖或手工替换校验值。
- 先阅读下面的使用范围及许可说明。建议另行保管个人存档。无需把游戏目录、账号信息或存档发给任何人。

## 安装与回退

把整个 ZIP 解压到一个独立的本地目录，避开游戏、存档和同步目录。双击 `Start.cmd`，每次选择一项。若脚本被系统策略拦截，请先核对来源与文件校验值，遵守设备的脚本执行策略。

| 选项 | 用途 |
| --- | --- |
| 1　检查环境 | 只读核对版本、隔离标记和构建环境。已安装本包时会核对现有文件。 |
| 2　构建并安装 | 首次从 GitHub 下载下方两个固定版本的开源项目，按清单校验所需输入，在本机编译。部署前备份将要改动的文件。 |
| 3　验证 | 核对启动器、修改器、已安装的插件、配置表和回退副本。 |
| 4　回退 | 关闭游戏和工具，按提示确认。恢复安装前的插件、配置和安装记录，保留独立工具、用户设置及本机备份。 |
| 5　进入工坊 | 校验后打开工坊启动器。选择「开始游戏」或「修改器」。 |

首次安装请依次用 1、2、3、5。首次使用修改器先启动一次游戏，等卡牌目录生成。启动器放在 `%LOCALAPPDATA%\SoloStoneWorkshop\1.1\工坊启动器 1.1`。回退记录放在 `%LOCALAPPDATA%\SoloStone\workshop-1.1-recovery`，请勿手动删除。回退不会倒退已经打出的游戏进度。恢复后重装同一版时可以复用已经校验过的构建。

安装及回退不写个人存档。游戏会照常保存进度。可选的独立存档工具会在你主动执行写入操作时修改所选存档，使用前请另外备份。工具里的「存档难度」沿用原有的三档，仅在游戏选择「跟随存档」时生效。大师难度请在游戏内设置。

遇到校验失败或异常中断，请保留现场和回退目录，先确认文件是否被占用或被其他工具改动，勿强行覆盖。

## 去哪里玩

| 功能 | 入口与范围 |
| --- | --- |
| 乱斗 | 「其他模式 → 乱斗模式」，每页 10 项。共 80 项，含 3 项历史核心规则、7 项经典改编和 70 项工坊玩法，可选 11 个职业。没有线上轮换、门票和奖励。 |
| 自选套牌 | 打开「修改器 → 跨职业组牌」，为我方、对手分别启用或恢复主牌。只开一侧，另一侧仍按玩法发牌。两侧都关，恢复该乱斗的默认发牌。英雄、回合事件和特殊规则仍然生效。 |
| 临时操作 | 先打开对局修改器。出牌阶段按 F8 显示或隐藏面板，可加手牌、洗入牌库或召唤。开局增益也能单独暂停。 |
| 电脑难度 | 载入档案后，在对局外点齿轮 → 选项 → SoloStone → 全模式难度。简单、普通、困难、大师从下一局生效。也可选「跟随存档」。大师在复杂局面下可能思考较久。 |
| 单人冒险 | 「其他模式 → 单人冒险」。13 个系列、425 个固定关卡，其中 167 关按本机牌表试战、258 关本地重制。150 关自选套牌，275 关由关卡配牌。部分关卡有进度要求，剧情指定的套牌与首领保留关卡安排。 |
| 普通对战 | 每页最多显示 9 副套牌，借用套牌可翻页找恶魔猎手和死亡骑士。经典模式按早期 9 职业规则选牌。 |

冒险有删减和改编，未逐关复原原版剧情、过场、语音、奖励、英雄分支及当期牌库。部分界面和技能仍有英文。少数卡牌或印次缺少实现或客户端资源，不能按全部卡牌完整还原理解。本版不含酒馆战棋。

## 手动构建与源码检查

可提前下载下面两个固定提交的源码 ZIP，保留压缩格式，分别重命名为表中的文件名，放在同一目录。使用 `-SourceDirectory` 时构建器不联网。使用 `-FetchSources` 时只请求这两个 GitHub 项目压缩包，校验实际使用的源码输入。两种方式任选其一。

| 文件名 | 来源 |
| --- | --- |
| `SoloStone.zip` | [KeyStarr / SoloStone，0ffe314](https://codeload.github.com/KeyStarr/SoloStone/zip/0ffe314546a780b715fdbe7841fa9ce1da7858e3) |
| `Chinese.zip` | [MyMasterYi / SoloStone-zh-CN，818a144](https://codeload.github.com/MyMasterYi/SoloStone-zh-CN/zip/818a144a2b7df95c709c7d60f488d1bc408163f3) |

在补丁目录打开 PowerShell 7，按需要单独运行命令。下例把两个 ZIP 放在当前用户的 `Downloads\WorkshopInputs` 下，展开与构建的目标必须是尚不存在的目录。

```powershell
# 只展开工坊源码、上游差异与声明，不需要游戏
.\Workshop.ps1 -Action Expand -Destination "$HOME\WorkshopSource"

# 只读检查，随后可任选独立构建或安装
.\Workshop.ps1 -Action Check
.\Workshop.ps1 -Action Build -SourceDirectory "$HOME\Downloads\WorkshopInputs" -Destination "$HOME\WorkshopBuild"

# 安装到已经登记的离线副本，自动在专用目录构建
.\Workshop.ps1 -Action Install -SourceDirectory "$HOME\Downloads\WorkshopInputs"
.\Workshop.ps1 -Action Verify
```

如需指定 Python，追加 `-Python` 和本机 `python.exe` 的完整路径。六份新增文件补丁由 `expand.py` 按路径和行数展开，`Engine.patch`、`Plugin.patch` 和 `Pools.patch` 由展开后的 `tools/sources.py` 校验并应用。请保留原有换行格式和 `SHA256SUMS`。本机构建结果可能包含客户端数据，请勿上传或再分发。

## 验证范围与使用声明

在同一台 Windows 电脑上完成过从源码构建、隔离部署与回退测试。自动检查覆盖 80 × 11 个乱斗职业开局、3,520 种双方套牌开关组合和 425 个固定冒险开局。自动化验证无法替代通关、平衡评测或跨机兼容测试。尚未完成逐关人工通关和其他电脑的实机安装验证。

工坊改动由维泽煎熬（AmorZX2）维护。感谢 KeyStarr、SoloStone 贡献者、SabberStone 团队和 MyMasterYi。工坊源码以 [GNU AGPL 第 3 版](LICENSE) 提供。上游声明及各自许可见 [CREDITS.md](CREDITS.md) 和 [Notices.patch](Notices.patch)。

本项目与暴雪娱乐无隶属、合作或背书关系。商标、游戏程序及素材的权利归相应权利人。开源许可不授予使用或传播游戏文件的权利。请在使用前查阅适用于你的[暴雪用户许可协议](https://www.blizzard.com/en-us/legal/2c72a35c-bf1b-4ae6-99ec-80624e1b429c/blizzard-end-user-license-agreement)和当地条款，注意其中对未经授权修改和第三方程序的限制。仅供离线单人环境，勿用于在线服务。
