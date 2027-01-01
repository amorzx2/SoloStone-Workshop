# 单机炉石工坊版 1.1.3

**[下载 1.1.3 完整工坊包](https://github.com/amorzx2/SoloStone-Workshop/releases/download/v1.1.3/SoloStone-Workshop-1.1.3.zip)**　·　**[工坊下载页](https://github.com/amorzx2/SoloStone-Workshop/releases/latest)**　·　只需要玩家 ZIP。自备战网版《炉石传说》。本包基于 [SoloStone](https://github.com/KeyStarr/SoloStone)，仅供非官方离线单人使用，不含游戏本体、卡图、预编译插件或个人存档。

## 这次更新

**单机对局可以切换 1× / 2×。** 在右下角齿轮旁，按钮显示当前倍速。点一下加速，再点一下恢复。打开齿轮菜单暂时恢复正常速度，关闭后继续。每局默认 1×，不用开修改器。只调对局播放速度，语音和按真实时间计算的倒计时可能不同步。

**已装工坊 1.1、1.1.1 或 1.1.2 测试版**　先退出游戏，用旧目录的「工坊菜单.cmd → 回退补丁」。完成后把新版解压到新目录，再双击「一键启动.cmd」。进度保留。完整工坊包只需下载这一份。

## 已经能玩 SoloStone 0.8.1，还没装工坊

**退出游戏、战网和 SoloStone → 完整解压本包 → 双击「一键启动.cmd」→ 按提示点「开始准备」。** 以后继续从「一键启动」进入。

之前明明有 0.8.1，却一直提示「需要 SoloStone 0.8.1」的玩家可以用这版。工坊会自动识别解压版，校验通过后从上游获取一份独立启动器（约 19 MB），沿用你的单机副本和存档。无需自己找 app 文件夹、移动启动器、改安装记录或卸载游戏。若提示选择隔离方式，请在 SoloStone 里选 **AppContainer** 后关闭窗口。

工坊会备份并更新这份单机副本的插件。启用期间请用工坊入口。想恢复原来的玩法，先退出游戏，打开「工坊菜单.cmd → 回退补丁」。回退保留存档和工坊专用启动器，不动原来解压的启动器。已有其他插件或版本不匹配时会停止。

支持指定的战网 **37.2.2.260747.258741** 和 **37.0.0**，延续 1.1.1 的冒险卡背修复。需要 64 位 Windows 10 / 11 和 .NET Framework 4.8。首次准备需联网获取开源项目和工具，共约 150 至 170 MB。只有首次创建离线副本时才需要另留一份游戏的硬盘空间。

## 第一次安装

1. 退出炉石，在屏幕右下角右键战网图标，选退出，等更新程序关闭。
2. 右键下载的 ZIP，选「全部解压」，放进一个独立的新文件夹。**不要解压到官服目录，也不要在压缩包里直接运行。**
3. 双击 **一键启动.cmd**。如果提示选择游戏文件，选官服炉石目录里的 `Hearthstone.exe`。点「开始准备」。
4. 出现 SoloStone 向导时，第 2 步选刚才的官服文件夹，第 3 步给单机副本选一个独立位置，建议路径只用英文字母和数字（例如 D:\Games\SoloStone），第 4 步选 **AppContainer**。按提示安装，完成后关掉向导，别点 Play。等工坊准备好，按提示进游戏。已有兼容副本会跳过部分步骤。

**以后玩**　退出战网，再双击「一键启动.cmd」。保留同级的 `Workshop` 文件夹。冒险和乱斗都在「其他模式」里。无需自己安装 Git、Python 或 PowerShell 7。

## 从旧工坊升级

1. 退出游戏、战网和修改器。建议在 SoloStone 启动器里点「Back up saves…」备份进度，再退出启动器。
2. 在**旧版**文件夹双击 **工坊菜单.cmd → 回退补丁**，确认完成。不要删旧目录，不要覆盖安装。
3. **战网更新不会自动更新单机副本。** 想同步到 37.2.2，请在 SoloStone 启动器点「Update client copy…」，选新版官服目录并保留回退副本。完成后退出启动器。继续用兼容的 37.0.0 副本可以跳过这一步。
4. 把新 ZIP 解压到**另一个文件夹**，双击新版「一键启动.cmd」。准备完成后，可从新版「工坊菜单.cmd → 验证安装」检查。工坊安装和回退不会改写个人存档。

<details>
<summary><b>找不到旧版入口</b></summary>

装过 1.1.1 可以[取回 1.1.1 的回退入口](https://codeload.github.com/amorzx2/SoloStone-Workshop/zip/a2a09279d77fe6e79e15998cb53b3b731ae4113e)。如果之前安装的是本仓库公开的 1.1，可[取回 1.1 的回退入口](https://codeload.github.com/amorzx2/SoloStone-Workshop/zip/d73d0938c5c50aff74feee55169f8e2557bead31)。完整解压后打开「工坊菜单.cmd」，只用「回退补丁」。这是旧版仓库归档，文件都在同一层。其他来源的改版请用原来的入口处理。

</details>

## 工坊里有什么

- **卡牌和中文**　对照 SoloStone 0.8.1，有实现标记的可收藏卡牌编号从 4,036 个增加到 6,532 个。不同印次分开统计。支持给乐队经理配三张备牌，给奇利亚斯豪华版选两个模块和外观。沿用 MyMasterYi 的简中补丁，续补牌名、说明、搜索和界面。
- **单人冒险**　「其他模式 → 单人冒险」。13 个系列、425 个固定关卡，含 167 关牌表试战和 258 关本地重制。150 关自己带牌，275 关指定套牌。剧情、语音、过场、奖励等仍有删减和改编。
- **乱斗**　「其他模式 → 乱斗模式」。80 项，支持 11 个职业。含 3 项历史核心规则、7 项经典改编和 70 项工坊玩法。部分普通选牌页每页 9 副牌，可以翻页。经典模式沿用 9 职业。
- **电脑对手**　载入档案后，在对局外点「齿轮 → 选项 → SoloStone → 全模式难度」。简单、普通、困难、大师从下一局生效，也可跟随存档。
- **修改器**　在「对局修改器 → 跨职业组牌」分别启用我方或对手的主牌。乱斗中没开的那一边按规则发牌，双方都关就恢复默认。英雄、开局和回合事件保留，剧情指定套牌与首领按关卡安排。先打开修改器，在出牌阶段按 **F8** 可叫出面板，加手牌、洗入或召唤。

还有少量卡牌未实现或缺少可用资源，部分界面和技能仍有英文。这里的数字不代表逐卡实测或完整复原。工坊不含酒馆战棋。

<details>
<summary><b>遇到问题、回退与存档</b></summary>

- **无法启动**　请完整解压，保留同级的 `Workshop` 文件夹。避免从压缩包、同步盘、网络路径、游戏和存档目录直接运行。检查文件是否齐全、磁盘空间是否足够。若 Windows 拦截脚本，先确认来源和下载页的 SHA-256，遵守设备的安全策略。请勿关闭防护。
- **显示的版本号不同**　战网显示 37.2.2.260747.258741 时，SoloStone 可能显示内部分支 37.2.0、构建号 258741。工坊以文件校验结果为准。
- **首次向导**　使用 [SoloStone 0.8.1](https://github.com/KeyStarr/SoloStone/releases/tag/v0.8.1) 建立独立副本。请阅读[上游安装提示](https://github.com/KeyStarr/SoloStone/blob/0ffe314546a780b715fdbe7841fa9ce1da7858e3/docs/INSTALL.md)。首次启动遇到兼容性或存档提示，先按原启动器说明检查。未完成向导时可以再次双击。不要改动原版目录、跳过校验或冒用其他安装的标记。
- **已有改版**　其他来源的改版请沿用原入口，1.1.3 不会覆盖已有改版。若你只需要原来的手动方式，仍可使用 `Workshop\Start.cmd`。
- **回退**　正常退出游戏和相关工具，打开「工坊菜单 → 回退补丁」并确认。回退复原插件和配置，保留个人进度、本机备份和独立工具。安装及回退不写个人存档。游戏照常保存进度。独立存档工具会按你所选操作写入存档，请先备份。其三档存档难度仅在游戏内选择「跟随存档」时生效。
- **文件位置**　便携工具和编译结果放在 `%LOCALAPPDATA%\SoloStoneWorkshop\1.1.3`。回退记录在 `%LOCALAPPDATA%\SoloStone\workshop-1.1-recovery`。若操作异常中断，请保留现场，勿手动删除回退记录。反馈问题时请隐去个人路径，无需发送游戏或存档。

</details>

<details>
<summary><b>网络慢时手动准备文件，或自行构建</b></summary>

可把以下文件放入解压目录的 `Workshop\Offline`（使用仓库平铺源码时为 `QuickStart.cs` 旁的 `Offline`），文件名按下表保留。无须解压。两个源码 ZIP 需同时提供。缺少的工具按需从对应上游获取，全新安装需要 Setup。已有无 app 目录的解压版使用下表的 SoloStone-0.8.1.zip。

| 文件 | 来源 |
| --- | --- |
| [SoloStone-Setup-0.8.1.exe](https://github.com/KeyStarr/SoloStone/releases/download/v0.8.1/SoloStone-Setup-0.8.1.exe) | KeyStarr / SoloStone |
| [SoloStone-0.8.1.zip](https://github.com/KeyStarr/SoloStone/releases/download/v0.8.1/SoloStone-0.8.1.zip) | KeyStarr / SoloStone，解压版自动准备使用 |
| [PowerShell-7.6.6-win-x64.zip](https://github.com/PowerShell/PowerShell/releases/download/v7.6.6/PowerShell-7.6.6-win-x64.zip) | Microsoft / PowerShell |
| [python-3.14.11-embed-amd64.zip](https://www.python.org/ftp/python/3.14.11/python-3.14.11-embed-amd64.zip) | Python Software Foundation |
| [SoloStone.zip](https://codeload.github.com/KeyStarr/SoloStone/zip/0ffe314546a780b715fdbe7841fa9ce1da7858e3) | KeyStarr / SoloStone，下载后改名 |
| [Chinese.zip](https://codeload.github.com/MyMasterYi/SoloStone-zh-CN/zip/818a144a2b7df95c709c7d60f488d1bc408163f3) | MyMasterYi / SoloStone-zh-CN，下载后改名 |

入口校验安装器、便携包及展开后的工具文件。构建时校验实际读取的源码和本机依赖。只读取指定客户端的本地资料来生成插件、牌表和桌面工具，不上传这些文件。请勿传播本机构建结果。

若已准备好兼容的独立离线副本和 AppContainer，可在 `Workshop.ps1` 所在目录用 64 位 PowerShell 7.4+、Python 3.10+ 自行操作。需要指定 Python 时追加 `-Python` 和 `python.exe` 完整路径。任选一条操作，展开和单独构建的目标目录须不存在。

```powershell
.\Workshop.ps1 -Action Expand -Destination "$HOME\WorkshopSource"
.\Workshop.ps1 -Action Check
.\Workshop.ps1 -Action Build -SourceDirectory ".\Offline" -Destination "$HOME\WorkshopBuild"
.\Workshop.ps1 -Action Install -FetchSources
.\Workshop.ps1 -Action Verify
.\Workshop.ps1 -Action Launch
```

六份新增文件补丁由 `expand.py` 展开，`Engine.patch`、`Plugin.patch` 和 `Pools.patch` 由 `tools/sources.py` 核对后应用。请保留原始换行和校验清单。

</details>

<details>
<summary><b>实测范围、来源与使用声明</b></summary>

1.1.3 在一台 Windows 电脑的 37.2.2 隔离副本里，使用新建档案通过游戏内按钮事件检查了两局标准对战。已核对 1× / 2×、菜单打开和关闭、结算恢复与再战默认速度。实机画面为 1920×1080。未测试其他电脑、全部模式、物理鼠标点击或音频同步。首次测试遇到路径字符转换错误，改用纯英文路径后正常启动。遇到类似启动报错请优先检查单机副本路径，保留原安装和存档。

1.1 曾在同一台 Windows 电脑完成工具下载、源码构建、隔离部署、重装与回退检查。工坊 1.1.1 已用指定的 37.0.0 和 37.2.2 分别完成编译，并在每版核对了 425 关固定冒险的开局卡背数据，其中 150 关自选套牌、275 关指定套牌，涉及 18 款主题卡背。还检查了 80 × 11 个乱斗职业开局和四档难度。本轮未进游戏核对卡背画面，未逐关人工通关，也未在第二台电脑完整安装。同步客户端不代表所有新卡效果都已实现。

工坊由维泽煎熬（AmorZX2）维护。感谢 KeyStarr 和 SoloStone 贡献者、SabberStone 团队及 MyMasterYi。工坊源码以 [GNU AGPL 第 3 版](LICENSE) 提供。上游声明及许可见 [CREDITS.md](CREDITS.md) 和 [Notices.patch](Notices.patch)。

本项目与暴雪娱乐无隶属、合作或背书关系。游戏、素材和商标的权利归相应权利人。开源许可不授予游戏文件的传播权。使用前请查阅适用于你的[暴雪用户许可协议](https://www.blizzard.com/en-us/legal/2c72a35c-bf1b-4ae6-99ec-80624e1b429c/blizzard-end-user-license-agreement)和当地条款，注意其中对未经授权修改和第三方程序的限制。仅供离线单人环境，请勿用于在线服务。

</details>
