# jump 素材、作者与许可清单

核对与下载日期：**2026-12-25**；倒挂刺画笔、四首原创循环曲和新增原创音效补充记录于 **2026-12-26（Asia/Hong_Kong）**。本清单覆盖随项目保存的全部美术、字体、音乐和音效。所有第三方素材在使用前均核对了发布页或随包许可证；外部素材只有 **CC0 1.0** 与 **SIL OFL 1.1**，没有 NC、ND、付费、来源不明或从其他游戏提取的素材。

## 1. 第三方与第三方衍生美术

### 1.1 Kenney — Pixel Platformer 1.2

- 素材包：**Pixel Platformer (1.2)**，作者/发行：**Kenney**（www.kenney.nl），原包创作日期：2023-10-07。
- 官方页面：https://kenney.nl/assets/pixel-platformer
- 下载来源：从上述官方页面下载的 `kenney_pixel-platformer.zip`（260,312 字节）；原始 `License.txt`、`tilemap_packed.png`、`tilemap-characters_packed.png` 等保存在 `tools/sources/kenney_pixel-platformer/`，可直接重新运行生成器。
- 许可证：**CC0 1.0 Universal**（公有领域贡献）。官方许可原文：`assets/licenses/Kenney-Pixel-Platformer-CC0.txt`；CC0 法律文本：`assets/licenses/CC0-1.0-legalcode.txt`。
- 要求署名：**无**。Kenney 请求（非强制）可署名 `Kenney` 或 `www.kenney.nl`；本项目在此致谢。
- 下载日期：2026-12-25。

所有下列文件均由 `tools/generate_art.py` 从该包素材、以最近邻放大和程序化像素叠加/改色制作，属于衍生美术；作者归 Kenney，修改由 jump 项目完成并同样以 CC0 1.0 提供。

| 运行时文件（均位于 `assets/art/`） | 素材名 / 加工方式 | 作者 | 来源 URL | 许可证 | 要求署名 | 下载日期 |
|---|---|---|---|---|---|---|
| `tiles/tile_ground_top.png` | Pixel Platformer — `tilemap_packed.png` 第 0 号图块，18px→40px | Kenney | https://kenney.nl/assets/pixel-platformer | CC0 1.0 | 无 | 2026-12-25 |
| `tiles/tile_soil_fill.png` | Pixel Platformer — `tilemap_packed.png` 第 4 号图块，18px→40px | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `tiles/brick_detective.png` | Pixel Platformer — `tilemap_packed.png` 第 80 号砖块图块 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `tiles/brick_detective_ghost.png` | 第 80 号砖块 + 青色蒙版/半透明 + Press Start 2P 绘制的 `?`（编辑模式标识） | Kenney；字体见第 3 节 | 同上 + 字体来源见第 3 节 | CC0 1.0 + SIL OFL 1.1（字体部分） | 无（CC0）；字体版权声明随项目保留 | 2026-12-25 |
| `tiles/breakable_floor.png` | 第 0 号地面 + 暖色混合 + 手绘像素裂纹 | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `tiles/breakable_floor_cracked.png` | `breakable_floor.png` 的压暗、加裂纹版本 | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `tiles/moving_wall.png` | 第 80 号砖块 + 琥珀改色 + 警示条纹 | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/oopi_idle_00.png` … `oopi_idle_07.png`（8 个文件） | Pixel Platformer — `tilemap-characters_packed.png` 角色帧 00–07，24px→36px 最近邻 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/oopi_run_00.png` … `oopi_run_07.png`（8 个文件） | 取上述第 00/01 号角色帧，做像素级倾斜/拉伸的跑步姿态 | Kenney；姿态修改由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/oopi_jump_00.png`、`oopi_jump_01.png` | 第 00/01 号角色帧，抬高/旋转的起跳姿态 | Kenney；姿态修改由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/oopi_fall_00.png`、`oopi_fall_01.png` | 第 00/01 号角色帧，压扁/倾斜的下落姿态 | Kenney；姿态修改由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/app_icon.png` | 第 00 号 O 帧 + 原创深蓝徽章边框 | Kenney O；边框由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_01.png` | 画笔 `#`：`tiles/tile_ground_top.png` 缩略图 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_04.png` | 画笔 `P`：`characters/oopi_idle_00.png` 缩略图 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_07.png` | 画笔 `?`：`tiles/brick_detective_ghost.png` 缩略图 | Kenney；问号来自 Press Start 2P | 同上 + 字体来源见第 3 节 | CC0 1.0 + SIL OFL 1.1（字体部分） | 无（CC0）；字体版权声明随项目保留 | 2026-12-25 |
| `ui/brush_08.png` | 画笔 `B`：`tiles/breakable_floor_cracked.png` 缩略图 | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_09.png` | 画笔 `M`：`tiles/moving_wall.png` 缩略图 | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/enemy_crawler_00.png`、`enemy_crawler_01.png` | Pixel Platformer — `tilemap-characters_packed.png` 第 13/14 号角色帧，24px→36px 最近邻；对应 `C` 爬行小怪两帧 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/enemy_hopper_00.png`、`enemy_hopper_01.png` | Pixel Platformer — `tilemap-characters_packed.png` 第 11/12 号角色帧，24px→36px 最近邻；对应 `J` 跳跃小怪两帧 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `characters/enemy_flyer_00.png`、`enemy_flyer_01.png`、`enemy_flyer_02.png` | Pixel Platformer — `tilemap-characters_packed.png` 第 15/16/17 号角色帧，24px→36px 最近邻；对应 `F` 飞行小怪三帧 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_11.png` | 画笔 `W`：`tiles/moving_wall.png` 缩略图（本次增补的机关墙画笔） | Kenney；叠加由 jump 原创 | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_17.png` | 画笔 `C`：`characters/enemy_crawler_00.png` 缩略图 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_18.png` | 画笔 `J`：`characters/enemy_hopper_00.png` 缩略图 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |
| `ui/brush_19.png` | 画笔 `F`：`characters/enemy_flyer_00.png` 缩略图 | Kenney | 同上 | CC0 1.0 | 无 | 2026-12-25 |

## 2. jump 原创程序化美术（非外部下载）

以下文件全部由项目内 `tools/generate_art.py` 用 Pillow 从零绘制（没有使用外部图片或 AI 生图）。作者：**jump 项目**；项目以 **CC0 1.0 Universal** 发布这些自制素材，无强制署名、无额外限制。创建日期：2026-12-25。风格与配色参考了上述 Kenney 包，但不含其像素内容。

| 运行时文件（均位于 `assets/art/`） | 素材名 / 内容 | 作者 | 来源 | 许可证 | 要求署名 | 下载/创建日期 |
|---|---|---|---|---|---|---|
| `tiles/platform_oneway.png` | 薄荷/木质单向平台像素图 | jump 项目 | `tools/generate_art.py`（本地源码，无 URL） | CC0 1.0 | 无 | 2026-12-25（创建） |
| `tiles/spike.png` | 三枚薄荷色固定尖刺像素图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `fx/jump_ring.png` | 二段跳薄荷圆环与亮点 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `characters/flag_00.png`、`flag_01.png`、`flag_02.png` | 三帧飘动薄荷终点旗 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `background/bg_sky_1.png`、`bg_sky_2.png` | 两个章节的渐变夜空、月亮与星点，1280×720 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `background/bg_far_1.png`、`bg_far_2.png` | 两个章节的远景天际线，可横向平铺/视差 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `background/bg_near_1.png`、`bg_near_2.png` | 两个章节的近景屋顶/机械剪影，可横向平铺/视差 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/alert.png` | 弹出预警小图标 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/clear_panel.png` | 过关结算面板九宫格底图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/hud_bar.png` | 深蓝/薄荷顶部 HUD 条 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/toast_panel.png` | 提示条面板底图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_00_empty.png` | 画笔 `1`：空格子的虚点标记 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_02.png` | 画笔 `=`：单向平台缩略图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_03.png` | 画笔 `^`：普通刺（不会生长）缩略图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_05.png` | 画笔 `G`：终点旗缩略图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_06.png` | 画笔 `S`：弹出地刺缩略图及原创上箭头 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `tiles/spike_ball.png`、`tiles/grow_spike.png`、`tiles/bounce_pad.png`、`tiles/drop_press.png`、`tiles/wall_switch_off.png`、`tiles/wall_switch_on.png`、`tiles/pulse_beam.png` | 本次增补的七张机关/开关像素图：刺球、放大刺、弹板、落锤、开关两态、脉动光束 | jump 项目 | `tools/generate_art.py::build_expansion_art()`（本地源码） | CC0 1.0 | 无 | 2026-12-25（创建） |
| `fx/stomp_star.png` | 踩死小怪时的原创星星爆点图 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `background/bg_title.png` | 原创 1280×720 标题页夜空、幕布、灯泡、月亮与屋顶剪影 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_10.png`、`brush_12.png`、`brush_13.png`、`brush_14.png`、`brush_15.png`、`brush_16.png` | 新画笔缩略图：刺球、墙开关、放大刺、弹板、落锤、光束（由本次原创图块/美术缩小） | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `ui/brush_20.png`、`brush_21.png` | 早期第三页的倒挂画笔缩略图（分别翻转 `tiles/spike.png` 与 `tiles/grow_spike.png`）；现第三页两格都是普通倒挂 `刺`，运行时改用普通刺贴图旋转显示，这两个旧缩略图文件仍在项目中但不再作为活动画笔显示 | jump 项目 | 同上（`build_expansion_art()` 中由本地图像翻转生成） | CC0 1.0 | 无 | 2026-12-26（创建） |

游戏中的圆环粒子/挤压缩放、调色、预警抖动、地刺缩放、碎块飞散、机关墙滑行和旗帜摆动由 GDScript 在运行时完成；`fx/stomp_star.png` 是上表所列的原创像素图，会由 Tween 播放缩放/淡出。`assets/theme.tres` 是引用 Fusion Pixel 的 Godot 主题资源，不是第三方图片。

## 3. 字体

| 运行时文件 | 素材名 | 作者 | 来源 URL | 许可证 | 要求署名 / 随附文本 | 下载日期 |
|---|---|---|---|---|---|---|
| `assets/fonts/PressStart2P-Regular.ttf` | **Press Start 2P Regular**（v16） | Copyright 2012 The Press Start 2P Project Authors (cody@zone38.net)；Reserved Font Name: Press Start 2P | 字体页：https://fonts.google.com/specimen/Press+Start+2P ；实际下载：https://fonts.gstatic.com/s/pressstart2p/v16/e3t4euO8T-267oIAQAu6jDQyK0nS.ttf （由 Google Fonts CSS 提供） | **SIL Open Font License 1.1** | 无强制署名；分发时须随附版权声明与 OFL 许可证，不得单卖字体，不得用保留字体名命名修改版。完整原文见 `assets/licenses/PressStart2P-OFL.txt` | 2026-12-25 |

说明：Press Start 2P 用于生成阶段绘制 `brick_detective_ghost.png` 与 `brush_07.png` 中的单个 `?` 字形；汉化后它不再直接用于 HUD 文字，但字体文件及 OFL 许可证仍随项目保留。中文 HUD 与编辑器文字使用的字体见下一节。

### 3.1 Fusion Pixel Font — 中文界面像素字体

| 运行时文件 | 素材名 | 作者 / 版权声明 | 来源 URL | 许可证 | 要求署名 / 随附文本 | 下载日期 |
|---|---|---|---|---|---|---|
| `assets/fonts/FusionPixel12-zh_hans.otf.woff2`（694,824 字节） | **Fusion Pixel Font 12px proportional — zh_hans（OTF/WOFF2）**，v2026.11.10 | Fusion Pixel Font：Copyright (c) 2022, **TakWolf**（https://takwolf.com）；融合的 Ark Pixel Font：Copyright (c) 2021, TakWolf；Cubic 11 / M+ / M+ BITMAP FONTS 与 Galmuri 的版权声明见随附组件许可 | 项目：https://github.com/TakWolf/fusion-pixel-font ；发布页：https://github.com/TakWolf/fusion-pixel-font/releases/tag/2026.11.10 ；实际下载包：https://github.com/TakWolf/fusion-pixel-font/releases/download/2026.11.10/fusion-pixel-font-12px-proportional-otf.woff2-v2026.11.10.zip （4,913,064 字节） | **SIL Open Font License 1.1** | 无强制界面署名；再分发须保留版权声明与完整 OFL 许可文本，不得单卖字体，不得用保留字体名命名修改版。本清单向 TakWolf 及上游字体作者致谢 | 2026-12-25 |

该字体的 WOFF2 由 Godot 4.8 直接加载（`scripts/title_screen.gd`、`scripts/hud.gd`、`scripts/editor.gd` 及主题资源），用于标题页、主线 HUD、暂停/结算面板、编辑器和中文提示；窗口画布仍为 1280×720，像素字体按整数/最近邻方式排版。它只替代界面文字显示，不改变任何玩法或素材来源。

随包保存的许可原文：`assets/licenses/FusionPixel/OFL.txt`（Fusion Pixel Font 主 OFL）、`assets/licenses/FusionPixel/ark-pixel/OFL.txt`（Ark Pixel Font，Copyright (c) 2021 TakWolf）、`assets/licenses/FusionPixel/cubic-11/OFL.txt`（Cubic 11、JF Dot M+H 12 / M+ FONTS PROJECT、M+ BITMAP FONTS / COZ 等组件声明的完整文本）与 `assets/licenses/FusionPixel/galmuri/LICENSE.txt`（Galmuri，Copyright (c) 2019–2025 Lee Minseo）。上述上游文件均由官方发布包原样附带，项目未删改。

## 4. 音乐与音效

### 4.1 保留的第三方背景音乐（当前主流程不播放）

| 运行时文件 | 曲名 / 素材名 | 作者 | 来源 URL | 许可证 | 要求署名 | 下载日期 |
|---|---|---|---|---|---|---|
| `assets/audio/music/level1.mp3` | **5 Chiptunes (Action)** — `level1.mp3`（1,608,620 字节） | 作曲：**Juhani Junkala**；OpenGameArt 页面发布/上传：SubspaceAudio | 页面：https://opengameart.org/content/5-chiptunes-action ；直接文件：https://opengameart.org/sites/default/files/level1.mp3 | **CC0 1.0 Universal**（页面 License(s) 标为 CC0） | 无强制署名；在此感谢 Juhani Junkala / SubspaceAudio | 2026-12-25 |

`level1.mp3` 仍作为以前取得的 CC0 素材随包保留以便溯源。`scripts/main.gd` 的 `MUSIC_TRACKS` 现在只播放下方 4.2 的四首原创循环曲；旧曲不再作为标题、主题或结算音乐。许可原文见 `assets/licenses/CC0-1.0-legalcode.txt`。

### 4.2 本项目原创音乐（非外部下载）

以下循环曲由 `tools/generate_music.py` 使用 Python 标准库 `wave`、方波/三角波/铃音和程序噪声从零合成，没有采样、没有第三方录音。作者：**jump 项目**；以 **CC0 1.0 Universal** 发布，无强制署名。创建日期：2026-12-26。

| 运行时文件（均位于 `assets/audio/music/`） | 素材名 / 用途 | 作者 | 来源 | 许可证 | 要求署名 | 下载/创建日期 |
|---|---|---|---|---|---|---|
| `title.wav` | 原创 92 BPM 32 拍像素旋律：标题主页循环曲 | jump 项目 | `tools/generate_music.py::title_track`（本地源码，无 URL） | CC0 1.0 | 无 | 2026-12-26（创建） |
| `theme_rooftop.wav` | 原创 132 BPM 屋顶主题：第 01 / 03 / 05 关及屋顶风格自定义关 | jump 项目 | `tools/generate_music.py::theme_rooftop` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `theme_switchyard.wav` | 原创 124 BPM 道岔主题：第 02 / 04 / 06 关及道岔风格自定义关 | jump 项目 | `tools/generate_music.py::theme_switchyard` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `results.wav` | 原创 110 BPM 32 拍结算循环曲：通关面板渐显后播放 | jump 项目 | `tools/generate_music.py::results_track` | CC0 1.0 | 无 | 2026-12-26（创建） |

### 4.3 本项目原创音效（非外部下载）

以下 WAV 由 `tools/generate_sfx.py` 使用 Python 标准库 `wave` 与自写方波/三角波/噪声包络从零合成，没有采样、没有第三方录音。作者：**jump 项目**；以 **CC0 1.0 Universal** 发布，无强制署名。前五个创建于 2026-12-25；`stomp.wav` 及以后九个新增音效创建于 2026-12-26。

| 运行时文件（均位于 `assets/audio/sfx/`） | 素材名 / 用途 | 作者 | 来源 | 许可证 | 要求署名 | 下载/创建日期 |
|---|---|---|---|---|---|---|
| `jump.wav` | 原创新 8-bit 上扫音：地面跳 | jump 项目 | `tools/generate_sfx.py`（本地源码，无 URL） | CC0 1.0 | 无 | 2026-12-25（创建） |
| `double_jump.wav` | 原创双音上扫：二段跳 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `land.wav` | 原创短促落地下扫音：落地 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `hurt.wav` | 原创下行失谐音：受击/重生 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `win.wav` | 原创琶音上扬音：抵达终点 | jump 项目 | 同上 | CC0 1.0 | 无 | 2026-12-25（创建） |
| `stomp.wav` | 原创短促上扫+噪声：从上方踩掉小怪 | jump 项目 | `tools/generate_sfx.py::stomp` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `wall_clamp.wav` | 原创低频+噪声：被机关移动墙碰死 | jump 项目 | `tools/generate_sfx.py::wall_clamp` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `spike_ball.wav` | 原创双音尖响：旋转刺球受击 | jump 项目 | `tools/generate_sfx.py::spike_ball` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `spike_pop.wav` | 原创上扫：膨胀刺命中 | jump 项目 | `tools/generate_sfx.py::spike_pop` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `drop_smash.wav` | 原创下沉重击：天花板落锤命中 | jump 项目 | `tools/generate_sfx.py::drop_smash` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `beam_zap.wav` | 原创抖动电子音：脉动光束命中 | jump 项目 | `tools/generate_sfx.py::beam_zap` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `spike_hit.wav` | 原创尖锐上扫：固定刺/弹出刺/尖刺受击 | jump 项目 | `tools/generate_sfx.py::spike_hit` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `enemy_bump.wav` | 原创颤动碰撞音：侧面/下方碰到小怪 | jump 项目 | `tools/generate_sfx.py::enemy_bump` | CC0 1.0 | 无 | 2026-12-26（创建） |
| `fall.wav` | 原创下行滑落音：O 掉出世界 | jump 项目 | `tools/generate_sfx.py::fall_out` | CC0 1.0 | 无 | 2026-12-26（创建） |

## 5. 随项目保存的许可证原文与合规声明

| 文件 | 内容 | 适用对象 |
|---|---|---|
| `assets/licenses/Kenney-Pixel-Platformer-CC0.txt` | 从 Kenney 官方 ZIP 原样复制的 `License.txt`，明确 CC0 且署名非强制 | Kenney Pixel Platformer 1.2 及其衍生美术 |
| `assets/licenses/PressStart2P-OFL.txt` | Press Start 2P 随字体附带的 SIL OFL 1.1 完整文本与版权声明 | `PressStart2P-Regular.ttf` |
| `assets/licenses/FusionPixel/OFL.txt` | Fusion Pixel Font 的主 SIL OFL 1.1 文本与 TakWolf 版权声明 | `FusionPixel12-zh_hans.otf.woff2` |
| `assets/licenses/FusionPixel/ark-pixel/OFL.txt` | Ark Pixel Font 的 SIL OFL 1.1 文本与版权声明 | Fusion Pixel 的上游 Ark Pixel 组件 |
| `assets/licenses/FusionPixel/cubic-11/OFL.txt` | Cubic 11 的组件许可全文（含 M+ / M+ BITMAP FONTS 声明） | Fusion Pixel 的上游 Cubic 11 组件 |
| `assets/licenses/FusionPixel/galmuri/LICENSE.txt` | Galmuri 的 SIL OFL 1.1 文本与版权声明 | Fusion Pixel 的上游 Galmuri 组件 |
| `assets/licenses/CC0-1.0-legalcode.txt` | Creative Commons 官方 CC0 1.0 法律文本（从 https://creativecommons.org/publicdomain/zero/1.0/legalcode.txt 取得） | Kenney 素材、保留的 level1.mp3，以及本项目以 CC0 发布的原创美术、音乐和音效 |
| `tools/sources/kenney_pixel-platformer/License.txt` | 官方包内许可证副本，便于重新运行素材生成器时一起保留 | Kenney 原始输入素材 |

**合规结论：** 外部输入为 Kenney（CC0）、Press Start 2P（OFL 1.1）、Fusion Pixel Font 及其随包的上游 OFL 组件，以及保留但不参与当前播放的 Juhani Junkala / SubspaceAudio `level1.mp3`（CC0）；四首循环曲、全部音效、其余美术均为本项目脚本原创并自愿以 CC0 1.0 发布。未使用 CC-BY-NC、未标明许可、付费素材、其他游戏的素材或来源不明素材。若二次分发本项目，请保留本文件及 `assets/licenses/` 下全部许可证原文（含 Fusion Pixel 及其上游许可）。
