# PixelFX firearm flash frames

`firearm_flashes.png` contains the two flash frames from **Pistol shot** and the two contact-star frames from **Bullet impact**. The atlas mirrors the contact star to positive X and clips its rear at the struck surface. The game's particle system supplies 3D smoke and sparks.

The grid is 2 × 2. Each frame is 56 × 40 pixels with its pivot at (13, 20). The left and right columns hold ignition and cooling. The muzzle row is above the contact row.

- [Pistol shot](https://github.com/winkidney/pixelfx-godot/blob/main/src/fx/projectiles/muzzle-pistol.js), source blob `44e57bc92b0f17d9f74c16f68ff10c6baa6f7fce`.
- [Bullet impact](https://github.com/winkidney/pixelfx-godot/blob/main/src/fx/impacts/bullet-impact.js), source blob `88ac95432599715b51462367f11203cff207ea95`.
- The effects are by Patch. The Godot port is by winkidney. The recipes adapt [Sprite Fusion pixel-art VFX](https://www.spritefusion.com/pixel-art-vfx) by Hugo Duprez. [MIT license](../../../../data/pixelfx_firearm_mit.txt).
