# 正式游戏的演出与界面模块

| 要改什么 | 修改入口 | 生效范围 |
| --- | --- | --- |
| 台词、分支、镜头和演员动作的先后顺序 | [序章后半段剧情稿](../story/01_prologue_p2.yarn) | 0-7 餐吧、0-8 出租车三段对话和 0-9 车库。命令写在对应台词前，结束动作可写在台词后 |
| 对白和叙事文字的快慢 | [播放配置](../resources/story/story_playback.tres) | `text_speed_scale` 同时缩放 Yarn 对白、富文本逐字字幕、接待对话、开场、结局和每日结算。每句的速度差异以及显式停顿秒数均可保留 |
| 序章对话加速、提示音和角色声音 | [播放配置](../resources/story/story_playback.tres) | 三场 Yarn 演出共用角色音库、音高、逐字发声间隔和按住加速倍率 |
| 演出镜头震动力度 | [播放配置](../resources/story/story_playback.tres) | `shake_strength` 同时调整餐吧与出租车的震动。玩家也可通过“屏幕抖动”设置随时关闭 |
| 演出期间接管和归还角色控制 | [演出控制锁](../scripts/story/story_player_control_lock.gd) | 维修区伤员、仓库 Boss、站台转列车、列车 Boss 和 H06 登舱。重叠的演出都结束后才恢复该角色原有的移动、攻击和翻滚权限 |
| 上下黑边的高度、颜色和收放速度 | [电影遮幅](../resources/story/cinematic_letterbox.tres) | 餐吧和出租车的电影遮幅。气泡和分支按钮跟随同一可见区域布局 |
| 头顶气泡的底色、字号、描边、宽度、边距和淡入淡出 | [说话气泡主题](../resources/themes/speaker_bubble.tres) | 教程、维修区、仓库和列车 Boss、第一章角色、接待提示以及餐吧等使用共享气泡的场景 |
| 剧情选项的行高、字号、选中颜色和滑入 | [标准选项](../resources/ui/cinematic_choices.tres) · [紧凑选项](../resources/ui/compact_story_choices.tres) | 接待、伤员和序章使用同一选项组件。两套使用共同位置和无编号样式，紧凑预设仅保留原数字快捷键与输入行为 |
| 设置项名称、顺序、默认值、显示文案和可选值 | [玩家设置目录](../scripts/app/game_option_catalog.gd) | 主菜单、暂停菜单及手机设置共用同一份定义。存档键是稳定标识。新功能还需在实际使用处读取其设置值 |
| 维护终端的可选改装、提示和加成 | [维护改装目录](../scripts/story/maintenance_build_catalog.gd) | 第一章维护终端用同一条定义计算预览值和实际效果 |
| 开场、结局和结算文字的等待、跳字和淡入淡出 | [叙事文字播放控件](../scripts/ui/narration_screen.gd) · [叙事文本数据](../data/text_events) | 两种屏幕共用逐字时钟、前后停顿与段落推进。各文本事件可覆盖速度、位置、颜色或显示时长 |

## 通用剧情选项：以 206 室监控员问答为准

从 2026-12-11 起，新增或改造的 3D 场景交互式剧情选项沿用 [1-1 监控员问答](../scripts/levels/chapter_01/security_scientist_event.gd) 的出场顺序。不套用于主菜单、暂停设置、密码键位或纯旁白。

1. 按 E 发起交谈时，开始 [上下遮幅](../resources/story/cinematic_letterbox.tres)，同时用 [共用对白镜头](../scripts/dream/dream_3d_dialogue_camera.gd) 拉近到玩家和说话人之间。两者以同一段入场时间推进；默认遮幅入场 0.60 秒，共用镜头默认变焦系数为 0.80。206 室采用 0-7 餐厅选项镜头的倍率（35° → 23.6°），不共用餐厅的构图和速度。入场期间不要显示选项或接受选项输入。
2. 等遮幅和镜头都停稳，再用 [共用侧栏](../scripts/ui/dialogue/cinematic_choice_list.gd) 从右侧出场。按 640×360 逻辑画布定位在右侧安全区，一项和两项共用首行位置；长文字向右延展，不向左挪动整列。视觉只显示文字，不加 1/2 前缀；选中项为白色三角和向右淡出的圆角细边。保留已支持的键鼠导航与选择。
3. 对话期间隐藏战斗准星，使用普通鼠标指针，并避免点击选项触发攻击。对话读完、取消或走远时收回选项，镜头与遮幅同步退出，归还之前的指针和战斗显示。既有定制过场保留自身镜头，不因为改共用选项美术而另行接管。

新关卡使用同一套遮幅、对白镜头与侧栏组件，按 206 的实装顺序接线。正式机位验收至少确认进入顺序、选项位置、选择后不误触攻击、取消及走远复原。

## 在新关卡播放一段演出

将一个命名节点写入关卡的 Yarn 文件，在导演节点准备好角色和镜头之后调用共享播放器。下面的 `shake` 使用关卡提供的镜头偏移回调，签名为 `(amplitude: float, seconds: float)`。

```gdscript
const StoryDialogue := preload("res://scripts/story/prologue_story_dialogue.gd")

func start_arrival(camera: Camera3D, actor: Node3D, shake: Callable) -> void:
	var dialogue := StoryDialogue.attach_to(self, &"ArrivalDialogue")
	dialogue.yarn_path = "res://story/01_prologue_p2.yarn"
	var anchors := {&"p2": func() -> Vector3: return actor.global_position + Vector3.UP * 1.5}
	dialogue.play_yarn(&"Arrival", camera, anchors, {&"p2": actor}, {&"shake": shake})
```

```yarn
title: Arrival
---
<<shake 0.05 0.20>>
p2: 我到了。 #id:arrive #voice:p2
===
```

场景登记的动作名绑定实际演员、镜头或道具。动作按书写顺序执行，参数为数值。角色选择可用 Yarn 的 `->` 和 `<<set>>`，收尾可用 `<<on_finish 动作名>>`。通过 `sequence_finished` 接续玩法，离场或重开时调用 `stop_sequence()`。同名 `attach_to()` 会复用已有界面。餐吧的 `shot` 依次接受焦点 X、Z 偏移、视野角、变焦速度、焦点移动速度。

## 单独使用气泡、选项或遮幅

- 关卡已有 HUD 时，使用 `speech_bubble_host.gd` 的 `mount(hud, name)` 取得气泡。整句立即显示用 `bubble.present_hint(hud_point, text)`。逐字字幕先调用 `bubble.begin_caption(text, hud_point)`，再用 `bubble.set_typing_progress(ratio, visible_chars)` 推进。发言人移动时可调用 `bubble.set_speaker_hud_position(point)`。三维跟随模式下，把 `speech_bubble_host.gd` 实例加到 HUD，调用宿主的 `follow(camera, head_position)`。
- 在 HUD 添加 `cinematic_choice_list.gd`，连接 `option_picked(index)`，调用 `present(labels, default_index, safe_rect, framed)`。关卡通过 `handle_navigation(event)` 把导航输入交给选项，用返回值判断该次输入是否已处理。已有场景按钮可通过 `attach()` 和 `prepare()` 复用。
- 演出播放器可调用 `play_letterbox_transition(true)` 开启遮幅，传入 `false` 收回。若只需单独遮幅，把 `cinematic_letterbox.gd` 加到 HUD，调用 `set_framed()` 和 `target_safe_rect()`。
- 导演需要暂时接管玩家时，持有 `StoryPlayerControlLock.new(player)` 返回的对象，调用 `hold()`。传入 `hold(true)` 可保留持枪姿势。演出结束或取消时调用同一个对象的 `release()`。战斗对白可在构造时指定 `Mode.COMBAT_DIALOGUE`。

序章和第一章的剧本路径集中在 [Yarn 运行器](../scripts/story/yarn_script_runtime.gd) 的 `REI_PROLOGUE`、`P2_PROLOGUE`、`CHAPTER_ONE`。关卡可用 `get_line_text()` 查询单句，或用 `get_line_choice_texts()` 取选项。已编译的只读台词可复用，剧本或分支变量发生变化时重新读取。1-7 码头按字幕时间段切换台词。

楼体遮挡时的三维裁切、红海屏幕的宽高比适配各自使用原有渲染入口。关卡内的走位、碰撞、Boss 阶段和剧情触发条件由对应关卡负责。新增可玩的剧本时，把路径加入 Yarn 运行器的 `MAIN_BOOKS` 或 `STANDALONE_BOOKS`，导出器会按游戏版本自动打包原文。

跨场景的覆盖、等待就绪和揭幕已有[转场控制器](../scripts/ui/transition_director.gd)。接待等玩法对白的打断、选项和倒计时已有[对白控制器](../scripts/ui/dialogue/dream_dialogue_controller.gd)，进入、切换发言人与退出对话聚焦已有[三维对白镜头](../scripts/dream/dream_3d_dialogue_camera.gd)。
