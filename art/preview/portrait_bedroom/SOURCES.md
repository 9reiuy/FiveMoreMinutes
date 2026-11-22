# 立绘卧室的模型和材质

房间按现有卧室原画的固定机位建模。模型以米为单位，桌面约高 0.73 米。床架、枕头、床单、搭毯、地毯、窗框、窗帘和笔记本电脑均为可单独选择的几何体。原画来自项目的 `scenes/bedroom/bedroom.tscn` 及其引用的 `art/Badroom/` 图层。

## 实拍材质

| 用途 | 来源 | 制作者 |
| --- | --- | --- |
| 地板、床架、书桌和窗框的木纹 | [Wood Table 001](https://polyhaven.com/a/wood_table_001) | Dimitrios Savva、Rico Cilliers |
| 毯子、地毯、帘布和布面书脊 | [Rough Linen](https://polyhaven.com/a/rough_linen) | colormass、Rico Cilliers |
| 枕套、床单和床垫包边 | [Cotton Jersey](https://polyhaven.com/a/cotton_jersey) | colormass、Rico Cilliers |
| 墙面漆下的抹灰纹理 | [Plastered Wall 05](https://polyhaven.com/a/plastered_wall_05) | Charlotte Baglioni |

以上四套素材均使用 CC0。模型里保留了扫描得到的颜色纹理、OpenGL 法线和粗糙度。胡桃木桌面、烟熏木地板、灰米色墙漆、米白棉布和灰绿亚麻各有自己的固有色。木纹随构件方向展开，布面保留原扫描的高频法线。窗外的冷光和桌边的暖反光在 Godot 中实时计算。[Poly Haven 许可](https://polyhaven.com/license)

角色使用主界面已有模型的可编辑骨架和原贴图。卧室单独制作了侧卧持手机的姿势，后脑、前臂、髋部和脚边的床品按接触面调整。第一人称用药的手掌、抓握手和衣袖也取自这副骨架，桌上与手中的药瓶共用网格。工程内的 `tools/build_portrait_bedroom_avatar.gd` 可从已有角色资源重新生成四个姿势文件。[主界面角色来源](../screen_wall/avatar/ASSET_SOURCES.md)

## 关卡视角卧室

`level_bedroom.glb` 使用上面四套 CC0 扫描材质。书桌上的 CRT、四扇双段百叶柜、木地板和窗下棉褥的几何由 `tools/build_level_bedroom.py` 生成。窗外的电杆、架空线和远屋轮廓单独绘制在窗框后。可走动的主角直接使用正式关卡的 `dream_player.tscn`、角色图集和深度显示；窗边与电脑旁的光照由 Godot 实时计算。
