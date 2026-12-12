# 序章 0-7 至 0-9 配乐

| 关卡 | 曲目和作者 | 授权 | 游戏文件 | 原曲起点 | 循环时长 |
| --- | --- | --- | --- | --- | --- |
| 0-7 餐厅 | [Coffee House Bump](https://opengameart.org/content/coffee-house-bump) · OatCog | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `prologue_coffee_house.ogg` | 43.20 秒 | 76.80 秒 |
| 0-8 夜班出租车 | [Cold & Rainy](https://opengameart.org/content/purrple-cat-up-all-night-lofi-album) · [Purrple Cat](https://purrplecat.itch.io) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | `prologue_cold_rainy.ogg` | 20.74 秒 | 128 秒 |
| 0-9 B2 车库 | [Unsolved Investigation](https://opengameart.org/content/unsolved-investigation) · isaiah658 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `prologue_unsolved.ogg` | 0 秒 | 48 秒 |

Music by Purrple Cat (https://purrplecat.itch.io) — “Cold & Rainy” from Up All Night. Excerpted, equalized, looped, level adjusted and crossfaded for the game.

三曲保留原速，调整均衡与响度。餐厅和出租车曲目剪取整段乐句，平滑处理循环接缝。车库沿用原曲的完整循环。发行署名收在 [asset_attributions.txt](../../../data/asset_attributions.txt)。

[配乐控制脚本](../../../scripts/levels/prologue/night_shift_music.gd) 按试听版 C 的起拍与响度编排。上车时切入夜车曲，三位乘客共用同一次播放。最后一单关车灯时提前引入车库曲，俯冲时完成交接。检查手机时配乐先收轻再抬起，车离开后随最后一句淡出。
