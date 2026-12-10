# 共享的已批准家具

此目录由`tools/build_tutorial_approved_props.gd`从正式工程的`OfficeFurnitureCatalog.make_visual_for_style(kind,"approved_room")`和`furniture_face_textures.gd`生成。使用同一模型、32px/m逐面重排和稳定变体，不引用旧`art/Dream/3d_props`家具。

场景保存完整几何、逐面纹理和原着色器引用，Godot的3D编辑视图可以直接看到并移动这些实例。这里没有运行时隐藏旧家具再补一层贴图的依赖；正式家具将来更新时，重新执行生成器同步即可，不修改正式已批准的源资产。

柜子仍由第一章休息区使用。家具实例带有 `solid_size` 元数据，供使用场景设置碰撞范围。
