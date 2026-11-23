# 游戏动作拟音

武器出手和落地各一段，灭火器喷气一段，金属罐体回弹三段。这些音频均为 FiveMinuteMore 原创合成，使用 48 kHz 单声道 PCM。

喷气保留首次阀门开启声，持续段在采样点 40902 至 90279 之间循环。第一次物理碰撞或飞行结束时由罐体停止播放。

推开办公门使用 `office_door_push`。配电箱拉闸、合闸分别使用 `power_switch_off` 和 `power_switch_on`。弹壳首次落地使用 `shell_land`。这四段均单次播放。

## 玩家手电、拔枪和翻越

以下四段来自 Freesound 的 CC0 1.0 实录。素材从公开 HQ 试听中截取，经过轻度均衡和音量调整，以 48 kHz 单声道 PCM 保存。

| 游戏动作 | 资源 | 原录音区间 | 录音作者与来源 |
|---|---|---|---|
| 开手电 | `flashlight_on.res` | 0.148–0.221 秒 | Rudmer_Rotteveel · [Small Flashlight Click_on 01](https://freesound.org/people/Rudmer_Rotteveel/sounds/457458/) |
| 关手电 | `flashlight_off.res` | 0.122–0.161 秒 | Rudmer_Rotteveel · [Small Flashlight Click_on 02](https://freesound.org/people/Rudmer_Rotteveel/sounds/457463/) |
| 从空手切回手枪 | `pistol_draw.res` | 0.684–0.984 秒 | nioczkus · [Police 357 Pistol Unholster](https://freesound.org/people/nioczkus/sounds/415304/) |
| 翻越矮家具后落地 | `vault_land.res` | 0.279–0.651 秒 | elynch0901 · [Feet Landing On Ground](https://freesound.org/people/elynch0901/sounds/464489/) |

## 踢纸箱与手机合盖

两段均来自 Freesound 的 CC0 1.0 实录，按试听确认的剪辑和音量保存为 48 kHz 单声道 PCM。

| 游戏动作 | 资源 | 原录音区间 | 录音作者与来源 |
|---|---|---|---|
| 脚踢中纸箱 | `carton_kick.res` | 0.042–0.259 秒 | myluckyfeet · [kick cardboard box.wav](https://freesound.org/people/myluckyfeet/sounds/251648/) |
| 翻盖手机扣紧 | `phone_lid_close.res` | 0.011–0.139 秒 | ronoble · [Flip Cel Phone Snaps Shuts.wav](https://freesound.org/people/ronoble/sounds/276889/) |

## 玩家翻滚

B2 的蹬地、肩背触地和落脚使用三段 CC0 1.0 实录。三段保留试听版的均衡、淡出和音量，以 48 kHz 单声道 PCM 保存。

| 游戏动作 | 资源 | 原录音区间 | 录音作者与来源 |
|---|---|---|---|
| 翻滚蹬地 | `roll_push.res` | 14.311–14.394 秒 | fedsmoker · [boot steps on concrete foley](https://freesound.org/people/fedsmoker/sounds/208531/) |
| 肩背触地 | `roll_body.res` | 0.405–0.659 秒 | leonelmail · [BODY FALL - V HVY - DIRT](https://freesound.org/people/leonelmail/sounds/504626/) |
| 翻滚落脚 | `roll_feet.res` | 1.129–1.249 秒 | leonelmail · [BODY FALL - V HVY - DIRT](https://freesound.org/people/leonelmail/sounds/504626/) |

## 收枪、办公椅脚轮、安全帽和踢空

四段均取自 Freesound 的 CC0 1.0 实录，使用试听确认的 48 kHz 单声道剪辑。办公椅用 90 毫秒交叉淡化衔接循环。

| 游戏动作 | 资源 | 原录音区间 | 录音作者与来源 |
|---|---|---|---|
| 把手枪收回布套 | `pistol_holster.res` | 3.117–3.520 秒 | NoonerBear · [Taurus G2c Fabric Holster](https://freesound.org/people/NoonerBear/sounds/589846/) |
| 推动办公椅 | `office_chair_roll.res` | 12.077–13.398 秒 | MWsfx · [Office Chair - Rolling (Various).wav](https://freesound.org/people/MWsfx/sounds/573720/) |
| 戴上安全帽 | `helmet_fasten.res` | 3.325–3.572 秒 | julianosp · [helmet safety strap.wav](https://freesound.org/people/julianosp/sounds/649405/) |
| 踢空时衣料甩动 | `kick_miss.res` | 1.548–1.809 秒 | Nox_Sound · [Foley_Whoosh_Clothes.wav](https://freesound.org/people/Nox_Sound/sounds/495390/) |

## 拿出书本、踢开办公室金属门和上叉车

以下 CC0 1.0 录音保留试听版的剪辑和音量，均以 48 kHz 单声道 PCM 单次播放。

| 游戏动作 | 资源 | 播放增益 | 原录音区间 | 录音作者与来源 |
|---|---|---|---|---|
| 切换装备时拿出书本 | `book_draw.res` | -12.0 dB | 11.548–11.907 秒 | Abolla · [Books01.wav](https://freesound.org/people/Abolla/sounds/202535/) |
| 踢开关闭的办公室金属门 | `metal_door_kick.res` | -8.8 dB | 0.019–0.540 秒 | DeqstersLab · [Metal Door Impacted, Swings open](https://freesound.org/people/DeqstersLab/sounds/767041/) |
| 登上叉车 | `forklift_board.res` | -11.2 dB | 4.508–4.907 秒 | IENBA · [Footsteps on Metal](https://freesound.org/people/IENBA/sounds/698697/) |
