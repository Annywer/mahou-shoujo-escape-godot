# 动作拟音素材

以下来源均使用 CC0。游戏中的 WAV 经过裁切、均衡、混合与音量调整。滑轨和门轴使用交叉淡化制作循环。刷卡通过时的短鸣为合成音，叠加了卡片接触声。

| 来源 | 游戏用途 | 烘焙输入 |
| --- | --- | --- |
| [GboxMikeFozzy · Footsteps](https://opengameart.org/content/footsteps-0) | 通道脚步、起跳、落地 | 前四个 OGG，保留下载文件名 |
| [HaelDB · Footsteps Leather, Cloth, Armor](https://opengameart.org/content/footsteps-leather-cloth-armor) | 贴地脚步及落地的轻触层 | footsteps.zip |
| [artisticdude · RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack) | 衣料、刀刃、小件金属与挤压道具 | rpg_sound_pack.zip |
| [rubberduck · 100 CC0 SFX](https://opengameart.org/content/100-cc0-sfx) | 铰链、门闩、锁、塑料和碰撞 | 100-CC0-SFX_0.zip |
| [rubberduck · 100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) | 钥匙、铁丝、柜门薄板与金属把手 | 100-CC0-wood-metal-SFX.zip |
| [RodolpheKay · Opening/Closing an sliding door](https://bigsoundbank.com/opening-closing-an-sliding-door-s0336.html) | 滑轨滚动 | 0336.ogg |
| [Joseph SARDIN · Hacksaw](https://bigsoundbank.com/hacksaw-s0017.html) | 锯条往复切割 | 0017.ogg |

安装 Python 的 NumPy、SciPy 和 SoundFile 后，运行 `python art_source/bake_action_audio.py <录音所在目录>` 可从以上素材重制游戏音频。Godot 直接播放已导入的成品。
