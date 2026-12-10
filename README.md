# FiveMinuteMore

正在开发中的 Godot 俯视角动作游戏。本仓库是持续维护的游戏工程，包含代码、场景、美术、实际使用的音效和验证工具。

## 当前版本

| 分支 | 用途 |
|---|---|
| [`wip/linux-migrate-20261018`](https://github.com/9reiuy/FiveMoreMinutes/tree/wip/linux-migrate-20261018) | 当前开发版本，日常开发与同步从这里继续 |
| [`main`](https://github.com/9reiuy/FiveMoreMinutes/tree/main) | 保留的 v0.4.7 历史版本，代码停留在 2026 年 8 月 |

仓库默认分支指向当前开发版本。开发分支名称保留自早期迁移任务；当前 Windows 工程也使用这条分支。

## 运行

1. 使用 Godot 4.7 打开根目录的 `project.godot`，等待资源导入完成。
2. 按 F5 运行正式入口 `scenes/app/main.tscn`。
3. Windows 也可使用现有的 `tools/preview_screen_wall.cmd` 启动正式游戏。

统一使用 Forward+，当前 Windows 驱动为 Vulkan；内部游戏画面为 640×360，普通窗口为 1280×720。

## 关卡入口

从正式主菜单选「新游戏」进入吊屏教程，随后进入序章。0-6 车站上楼后依次经过 0-7 星轨餐吧、0-8 夜航出租和 0-9 返回车库，再进入 1-1 H06 机库。监控室科学家的生死影响 1-1 返程时三名员工的演出。1-7 的救援出租车演出结束后接 1-8 街区追逐，完成追逐后进入第一章结束画面。

Windows 下在工程根目录双击对应的启动文件。在 Godot 里打开同一行的场景，按 F6 运行。

| 关卡 | Windows 启动文件 | Godot 场景 |
|---|---|---|
| 教学关卡 | [教学关卡.cmd](教学关卡.cmd) | [Tutorial.tscn](scenes/levels/tutorial/Tutorial.tscn) |
| 序章独立试玩 · 0-1 至 0-6 | [序章.cmd](序章.cmd) | [Prologue.tscn](scenes/levels/prologue/Prologue.tscn) |
| 0-9 返回车库独立试玩 | [序章-0-9-返回车库.cmd](序章-0-9-返回车库.cmd) | [GarageReturn.tscn](scenes/levels/prologue/level_09/GarageReturn.tscn) |
| 第一章独立试玩 · 1-1 至 1-7 | [第一章.cmd](第一章.cmd) | [Chapter1.tscn](scenes/levels/chapter_01/Chapter1.tscn) |
| 1-8 街区追逐独立试玩 | [第一章-1-8-街区样板.cmd](第一章-1-8-街区样板.cmd) | [Chapter18District.tscn](scenes/levels/chapter_01/Chapter18District.tscn) |

关卡场景位于 [scenes/levels](scenes/levels)，对应逻辑位于 [scripts/levels](scripts/levels)。工程根目录也有带编号的序章单关入口。

## 工程目录

| 目录 | 内容 |
|---|---|
| `scenes/` | 正式入口、角色、关卡、界面和独立预览场景 |
| `scripts/` | 游戏逻辑、角色、战斗、表现与界面 |
| `shaders/` | 场景、角色、特效与界面着色器 |
| `art/`、`assets/`、`resources/` | 游戏美术和资源 |
| `sfx/` | 游戏音效及来源记录 |
| `data/` | 对话、配置与素材署名 |
| `tests/`、`tools/` | 验证、采集和启动工具 |
| `docs/` | 项目上下文、设计、测试说明与历史报告 |

## 开发资料

- [项目协作与美术规范](AGENTS.md)
- [当前项目上下文](docs/ai/PROJECT_CONTEXT.md)
- [游戏效果术语库](GLOSSARY.md)
- [素材来源与署名](data/asset_attributions.txt)

`.godot/`、`.runtime/`、导出产物、凭据和本地原始音效库不纳入版本控制。报告中的 `.runtime/` 链接指向开发机本地证据，不随仓库克隆下载。各项素材的来源和署名记录随工程保留。
