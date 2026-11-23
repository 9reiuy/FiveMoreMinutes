# 像素人物动作库

双击工程根目录的 `像素人物动作库.cmd` 即可试玩。在 Godot 中也可以打开 `res://scenes/preview/pixel_action_gallery.tscn` 按 F6。左上角选动作和外观，“转身”切换四种朝向，“重播”从头播放，左右方向键切换动作。默认并排显示黄帽工人和两位白衣同事。

## 正式关卡中的战斗敌人

黑制服员工与持枪守卫、黄帽工程师、女侍和战斗科学家从正式生成入口自动接入。人物继续使用各自原画的上衣、手套和鞋。巡逻使用 `walk`，追击和赶路达到跑速时切到 `run`，保留先迈出的那只脚。移动由关卡碰撞和 AI 驱动，动作按实际速度取样。

黑制服、工程师和两种科学家的裤腿都从上身图格的第 26 行（从 0 计）接入。站定时，正背两面都在衣摆下露出 4 行原画像素。女侍按裙摆单独对位。左右跑时，整个人物按动作库同一步相的角度向移动方向前倾，以支撑脚定住落点。反向跑和收步沿用同一过渡。持枪移动时，握枪手随胸口移动，枪口继续指向目标。

静止的持枪敌人使用 `gun_breathe`，胸口、双手和枪口一起起伏。携书或握棍时，握点落在本角色的手套上，挥击时交回专用战斗动作。徒手待机使用 `idle`，原有受击和枪声惊吓状态可分别触发 `flinch` 和 `shiver`。出拳、投瓶、击倒、起身与死亡也有各自的专用动作。H06 和飞行单位使用各自的机体动画。

状态选择和投瓶交接在 [employee_enemy.gd](../../scripts/entities/employee_enemy.gd) 与 [scientist_enemy.gd](../../scripts/entities/scientist_enemy.gd)。鞋、衣摆和手套的对位在 [employee_pixel_actions.gd](../../scripts/entities/employee_pixel_actions.gd)，机位、面朝方向和枪口投影在 [dream_3d_actor_depth_bridge.gd](../../scripts/dream/dream_3d_actor_depth_bridge.gd)。新增同骨架的外观后，可运行 [employee_pixel_actions_test.gd](../../tests/employee_pixel_actions_test.gd) 复查原画接缝、衣摆外露腿长、实机前倾角度、鞋底着地和反向跑时的枪口。

### 濒死爬行预览

独立预览可将关卡的 `enemy_wounded_crawl_chance` 设为 `0.15`。符合条件的致死攻击有机会让人形敌人直接丢掉武器并倒地。单手两次强拉、两次弱拉与实际地面位移同步，墙体阻挡时只留下已经拖过的血痕。进入状态后，下一次有效伤害立即完成击杀。4.32 秒内无人补击时，角色在原地停止呼吸并结算同一次击杀。

`tools/build_wounded_crawl.py --check` 校验五套外观的原画采样与衣摆接缝。`tests/enemy_wounded_crawl_test.gd` 用正式伤害入口核对概率、低位受击、掉枪、墙边与超时死亡。正式流程的随机触发率为零。

0-1 出口前的枪手在受到致死伤害时固定进入濒死爬行。交谈期间爬行和拖痕继续，倒计时停在动作末尾。选「杀死」使用 Rei 当前武器，徒手或无法装弹时用踢击。选「不杀死」立即退出对话并恢复原有的濒死倒计时，通往 0-2 的判定允许这名已缴械的枪手留在地上。

## 玩家走路和跑步

Rei 在 3D 关卡里用 `WASD` 按原速度跑步，按住 `Ctrl` 时以一半速度走路。两种步态沿用动作库的直腿、步频和前倾，同一只脚接着当前步相。松开方向键或撞墙停住后，约 0.14 秒收步。持枪后退时，身体随移动方向前倾，角色面朝准星。

[player_pixel_stride.gd](../../scripts/entities/player_pixel_stride.gd) 将步态套入玩家原画的八面朝向。[player_walk_run_test.gd](../../tests/player_walk_run_test.gd) 检查正式输入、墙面收步、每个朝向的鞋底与衣摆，以及持枪移动的枪口对位。

## 基础动作

| 名称 | 调用名 | 播放行为 |
| --- | --- | --- |
| 站立 | `stand` | 双脚着地，双手回到基准位置，保留眨眼 |
| 待机 | `idle` | 双手错开时间理衣，其余时间维持各自姿态 |
| 走路 | `walk` | 1.08 秒一个左右脚循环，32 帧。两条直腿从髋部换步，始终有一只鞋撑地 |
| 跑步 | `run` | 0.48 秒一个左右脚循环，32 帧。前倾、短支撑，每次换脚都有腾空。走跑互切保留先迈的脚 |
| 坐下 | `sit_down` | 1 秒落座，上身先前倾再回靠，衣摆铺开，两只鞋尖留在衣摆下面 |
| 坐姿 | `sit` | 直接摆出已经坐好的角色 |
| 长椅打盹 | `bench_doze` | 站立时先落座，已坐稳时直接打盹。每 4.12 秒有一浅一深两次低头，脚掌贴地 |
| 起身 | `stand_up` | 从坐稳到站立用 1 秒。坐到一半可以直接反向，打盹时先抬头再起身 |
| 原地起跳 | `jump` | 直腿蓄力蹬地，在原落点着地，1.30 秒后回到站立 |

跺脚调用 `worker.play(&"stomp")`。一只脚抬起，另一只撑地，约第 0.59 秒踏下，1.08 秒后在原地站稳。可在动作库的「演出动作」中选择「跺脚」。

| 情绪动作 | 调用名 | 播放行为 |
| --- | --- | --- |
| 嘲笑 | `mock` | 身体前倾，抬手掩嘴，间歇抖动 |
| 害怕发抖 | `shiver` | 后缩、双手收向胸口，短促的发颤之间有停顿 |
| 蹲下抱头 | `cover_head` | 0.60 秒后持续抱头，两只鞋尖各露出 2～3 行原画像素。调用 `stand` 或 `idle` 用 0.70 秒松手起身，也可在下蹲途中起身 |

| 演出动作 | 调用名 | 播放行为 |
| --- | --- | --- |
| 招手 | `wave` | 一只手抬至脸侧，摊掌挥动，另一只手垂下。2.14 秒后自动站稳 |
| 持枪呼吸 | `gun_breathe` | 循环呼吸，双脚着地，枪和握枪手随胸口起伏 |
| 枪口朝上预备 | `gun_ready_up` | 升到预备姿势后持续呼吸。可与 `gun_breathe` 连续互切，调用 `stand` 或 `idle` 收枪 |

H06 使用的演出动作也在同一资产中，包括等候 `wait`、示意过来 `signal`、回身 `rear`、稳住身体 `ride`、松一口气 `relief`、受惊 `flinch`、侧倒接触 `contact` 和倒地停留 `rest`。倒地后的角色随镜头保持侧身朝向屏幕。

## 关卡接入

实例化 `res://scenes/story/pixel_actor.tscn`，把根节点放在人物脚底位置。每个实例有自己的材质、动作播放器和时钟，动作资源 `res://resources/animation/pixel_actor_actions.tres` 由所有实例共享。

```gdscript
const ACTOR := preload("res://scenes/story/pixel_actor.tscn")

func stage_worker() -> void:
	var worker := ACTOR.instantiate() as PixelActorPerformance
	worker.skin = PixelActorPerformance.Costume.ENGINEER
	worker.style = PixelActorPerformance.Style.LEFT_HANDED
	add_child(worker)
	worker.global_position = $DoorMark.global_position
	worker.play(&"walk")
	worker.travel_direction = Vector3.LEFT
```

`travel_direction` 为零时原地播放，给出世界方向后按当前步幅平移。关卡已经负责碰撞和位移时，保持原地播放。用 `face_right` 选左右朝向，`face_away` 选背面。坐姿的根节点仍在鞋底。导演可用 `worker.pixel_to_world(worker.SEATING.CONTACT)` 对齐椅面，调用 `play(&"sit")` 将打盹的人叫醒，让人物继续坐着。道具可以每帧读取 `right_grip_world()`。

导演可以先将 `externally_driven` 设为 `true`，再添加实例。每帧在确定机位后调用 `advance(delta)`、`align_to_camera(camera)`。H06 在真实落地事件调用 `fall_to(脚底世界落点, 屏幕旋转弧度)`，侧倒、着地和静止共用动作库的过渡。复演用 `reset_pose()`。关卡负责对白、路径、碰撞及伤亡判定。

## 登记其他外观

三套随库外观来自工程原有的 Engineer、Scientist、Scientist2 原画，每套可以选六种表演节奏。使用其他像素画时，在角色的 `custom_appearance` 上指定 `PixelActorAppearance` 资源，登记身体图集、下身图集、接地轮廓及行号。左右手套可分别填写像素偏移，校准到新角色的手套中心。

沿用本作人物比例时，可以从模板起步。在工程目录执行下面两条命令，中间将模板中的身体、手套和裤腿替换为新人物自己的原画。

```powershell
python tools/build_worker_performance.py --template my_character.png
python tools/build_worker_performance.py --registered my_character.png --out art/characters/my_character
```

将生成的 `appearance.tres` 拖到角色的 `Custom Appearance` 属性即可。模板上排放三种眼帧、背面和两只手套，下排放正面与背面的上身、两只裤腿。生成器会自动做出该角色的走、跑、坐、起身和跺脚姿势，并检查两只鞋和衣摆是否相连。

- 身体图集每格 48 × 48。每行依次为睁眼、半闭眼、闭眼、背面、左手套、右手套。腿与衣服合成在画面中，手套由同一个材质绘制。
- 下身图集每格 48 × 17，对应原画第 31 至 47 行。每种外观各有正背两行，从左向右依次为 32 帧走、32 帧跑和 15 个坐姿阶段。图集下半部另外存放每个朝向的 17 个跺脚阶段。脸部沿用原图。
- `tools/build_worker_performance.py` 生成内置图集和接地轮廓。使用 `python tools/build_worker_performance.py --check` 可复核全部 576 张下身姿势，检查原站姿和衣摆到鞋子的连通性。使用不同规格的源图时先登记其原图坐标。
- `seated.png` 和 `seat_registration.gd` 登记整身坐姿、打盹和两手位置。重新登记外观时，两者由同一条生成命令写进 `appearance.tres`。已有自定义外观也可以沿用原坐姿，重新生成后即可使用长椅打盹。
