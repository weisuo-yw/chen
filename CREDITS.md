# 吧台手感试作 · 素材与来源

图像、基础音频和字体从原项目 tavern_v2 逐件复制。后续替换的实录音效与处理方式见 Foley 清单。以下是来源记录，未指定公开授权的项目插画、代码及合成音效不附加新的授权。原始图集保留未用分区，场景只显示表中所列物件。

## 画面

| 文件 | 像素 | 用途 | 原项目来源 |
|---|---|---|---|
| assets/art/workshop.png | 1672 × 941 | 暖木桌面 | 内置 ImageGen，原创插画 |
| assets/art/drawer_oak.png | 1536 × 1024 | 橡木抽屉内腔、前板、铜座与拉环 | 原工程 tavern_v2/assets/external/kitchen_stage1/drawer_oak.png，沿用原图集切片 |
| assets/art/spoon_main.png | 887 × 1774 | 黄铜扭柄吧勺，手持、搅拌与收纳 | 本项目内置 ImageGen，参考冰夹的黄铜与暖光水彩笔触 |
| assets/art/spoon_hang.png | 1024 × 1536 | 挂壁吧勺，杯沿卡扣与斜俯视椭圆勺背 | 内置 ImageGen，以主体勺的两个视角草稿为参考 |
| assets/art/workbench-fixtures.png | 1536 × 1024 | 绿色调制垫 | 内置 ImageGen，以当前项目插画为参考 |
| assets/art/tavern-containers.png | 1536 × 1024 | 晶面宽口杯 | 内置 ImageGen，以游戏实机工作台为配色、笔触与视角参考 |
| assets/art/tavern-ingredients.png | 1536 × 1024 | 单份方冰 | 内置 ImageGen，以当前项目插画为参考 |
| assets/art/garnishes-m4.png | 1261 × 1247 | 单份青柠角 | 内置 ImageGen，以当前酒馆的插画和光线为风格参考 |
| assets/art/prop_lime_dish.png | 380 × 218 | 青柠碟 | 项目 ImageGen · review/prep_props/README.md |
| assets/art/prop_ice_bucket.png | 362 × 382 | 冰桶 | 项目 ImageGen · review/prep_props/README.md |
| assets/art/ooze_vat.png | 1391 × 1131 | 软泥缸 | 原创 · ImageGen · 以项目铜杯及研钵为材质参考 |
| assets/art/lemon.png | 160 × 224 | 鲜榨柠檬汁 有塞 | 项目 ImageGen · review/drink_bottles/inventory.txt |
| assets/art/lemon_open.png | 160 × 224 | 鲜榨柠檬汁 无塞 | 项目瓶口修复稿 · review/open_bottles/mouth_inventory.json |
| assets/art/gin.png | 160 × 218 | 精灵杜松子酒 有塞 | 项目 ImageGen · review/drink_bottles/inventory.txt |
| assets/art/gin_open.png | 160 × 218 | 精灵杜松子酒 无塞 | 项目瓶口修复稿 · review/open_bottles/mouth_inventory.json |
| assets/art/sparkling.png | 169 × 495 | 气泡水 有塞 | 项目原有气泡水立绘 |
| assets/art/sparkling_open.png | 169 × 495 | 气泡水 无塞 | 项目瓶口修复稿 · review/open_bottles/mouth_inventory.json |

旧路径以原仓库为根。桌面和图集在 tavern_v2/assets/art，母体在 tavern_v2/assets/prep_props，瓶图与玻璃缸在 tavern_v2/assets/external/kitchen_stage1。切图按原 assets/manifest.json，瓶口及水柱取自 config/pour_visual.json，青柠挤汁色值沿用 lime_juice。原图来源说明仅限原项目记录。

<details>
<summary>吧勺双态贴图的生成提示词（内置 ImageGen）</summary>

**spoon_main.png**

Use case: illustration-story. Production transparent sprite for a small hand-painted fantasy tavern mixing game. Input 1 is a reference for the exact hammered honey-coloured antique brass, warm brown fine ink contour and painterly texture of the ice tongs and metalwork. Input 2 is for the watercolour handling and the light from upper left. Do not depict any reference props.

Create exactly ONE single exquisite long handled antique brass cocktail stirring spoon, full length perfectly VERTICAL, aligned dead straight down the centre line of a tall portrait image. Orthographic front elevation, small rounded closed lotus-bud finial at the very top (a plump ball with softly incised petal folds), two modest turned collars, long slender but sturdy spiralling twist-forged brass shaft like a classic barman's spoon, simple graceful polished oval concave spoon bowl at BOTTOM facing the camera straight on, clearly readable and quite generous. Width of oval bowl about one sixth of total height, height of bowl about one quarter of total height. Shaft about 1/4 the width of the bowl. Finial about half the width of the bowl. Finial, handle and bowl all perfectly centred on same vertical axis. No hooks here.

Warm luminous traditional storybook watercolour and opaque gouache with fine coloured pencil stipple, intricate dry brush hatching, little hammer marks, antique bronze shadows and honey amber, cream tiny reflective edge catches. Rich painterly midtones, subtly textured patina, visible warmth, restrained details that read well at small size. No vector gradient or 3D photo render. Warm dark sepia outline, not black. Whole spoon from top to bottom on completely transparent alpha background, no surroundings, no shadow, no glass, no frame, no writing. Fill 93% of the image height, preserve transparent padding above and below.

**spoon_hang.png**

2026-12-24 重绘。参考图一为以 `spoon_main.png` 为基础的背面草图，参考图二为同一把勺的低角度侧视草图。下方为内置 ImageGen 生成定稿的提示词。

Please illustrate one specific IN-BETWEEN angle of the SAME antique brass cocktail spoon. Reference 1 shows the spoon bowl viewed too directly from the back, reference 2 is too edge-on and flat. I need the exact intermediate 3/4 view where its turned-over bowl is an unmistakeable, regular, graceful complete OVAL gently poised to shed liquid to the right. The end is broad and rounded, not pointed. The bowl is tilted down and to the right at about 26 degrees below horizontal. Its projected shape should be a neat generous ellipse with short diameter HALF its long diameter. Show the uninterrupted rounded near rim, the gently convex top of the softly hammered bronze spoon bowl lit from above left and a rounded shadowed lower edge catching one fine glimmer of light. No concave interior.

Clean graceful transition from long slender diagonal twisted handle into the spoon head, via a very short gently curved neck widening gradually into the bowl. No L bend, no elbow, no kink. Keep the elegant long straight handle inclined about 24 degrees from vertical. The bowl is modest in size relative to the long shaft, about one quarter the length of the utensil. Same ornamental flower-bud finial, small turned ring collars framing the spiral shaft, a fine small brass pocket hook arching out to the left with a short downturned end, near midshaft. A lightweight recognizable usable bartender's tool, not a ladle.

One complete isolated alternate pose of this single utensil on a transparent portrait canvas, same warm golden-brass gouache and watercolour painting with little honey-coloured highlights and fine warm umber pencil edges, with the finial upper left and spoon bowl lower right. Fill most of the image without clipping; clean transparent background with absolutely NO halo, no shadows outside the silhouette, no objects, no water or glass, no people, no text, no illustration board. It is important to return ONLY ONE spoon.

</details>

## 字体

[霞鹜文楷 GB Lite Medium](https://github.com/lxgw/LxgwWenkaiGB-Lite/releases/tag/v1.530) · 版权归原作者，原文件位于 assets/fonts，随附 [SIL OFL 1.1 原文](assets/fonts/LXGWWenKai-OFL.txt)。

## Foley

文件位于 `assets/audio/`，表中省略 `.wav`。游戏直接读取 WAV。旧工程的素材来源和停用录音保留在表中。`checks/bake_water.cjs` 仅用于复现青柠果肉声。当前冰块、倒水、滴水和软泥缸吸收声均来自实录。

| 片段 | 标题与来源 | 作者 | 许可记录 |
|---|---|---|---|
| ice_drop_water、ice_clink_ice_01–04 | [Ice Poured Into Drink · Freesound #527325](https://freesound.org/people/Clearwavsound/sounds/527325/) | Clearwavsound | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) · 署名 |
| ice_clink_wall_01–04 | [Ice clinking in glass.wav · Freesound #542430](https://freesound.org/people/200154michaela/sounds/542430/) | 200154michaela | [CC BY-NC 3.0](https://creativecommons.org/licenses/by-nc/3.0/) · 署名，限非商业用途 |
| pour_liquid、vat_pour | [cocktailpour · Freesound #788277](https://freesound.org/people/aspenholden/sounds/788277/) | aspenholden | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| slosh_01–04 | [water_splashing.wav · Freesound #196399](https://freesound.org/people/scottemoil/sounds/196399/) | scottemoil | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| sparkling_fizz_01、sparkling_swirl_01–02 | [Fizzing & Bubbling (Bicarbonate of Soda / Baking Powder) · Freesound #408121](https://freesound.org/people/Idalize/sounds/408121/) | Idalize | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) · 署名，限非商业用途 |
| drop_01 | 用户提供的 `raw_foley/drop_01.wav.wav`，柠檬汁与青柠角落滴 | 未提供 | 未提供 |
| vat_bubble_01 | 用户提供的 `raw_foley/vat_bubble_01.wav.wav`，软泥缸吸收气泡 | 未提供 | 未提供 |
| ice_drop_empty_01–02、ice_stir_01–02、pour_over_ice、ice_shake_01–03 | [Freesound · stevielematt](https://freesound.org/people/stevielematt/) · ICE-CUBES_44100，用户提供原录音 `raw_foley/ice_pack_01.wav` | stevielematt | CC0 1.0（按随录音提供的来源信息） |
| droplet_01–04、wet_glass_01–02、pulp、vat_trickle、vat_bloop，以及旧 lemon_drop、lime_drop | 基于下列 pour 录音再制与程序合成 | Rudmer_Rotteveel / 本原型 | 录音 CC0 1.0，自制合成部分项目内部 |
| bubble_sip_01–04、shaker_hit_01–04（旧版，停用） | Vessel motion synthesis · tools/bake_motion_audio.cjs | 原项目合成 | 项目内部 |
| pour、bubble_sip_01–04、ooze_gulp、ooze_pop | [Water pouring into glass bowl 01](https://freesound.org/people/Rudmer_Rotteveel/sounds/700352/) | Rudmer_Rotteveel | CC0 1.0 |
| place、pickup_cup | [Glass lying on a table](https://bigsoundbank.com/glass-lying-on-a-table-s0215.html) | BigSoundBank | CC0 1.0 |
| pickup_bottle、place_bottle | [Pickup or Set down glass bottle.wav](https://freesound.org/people/nicklas3799/sounds/467365/) | nicklas3799 | CC BY 4.0 |
| ice_glass（旧版，停用） | [IndividualIceCube44-24b.wav](https://freesound.org/people/ahill86/sounds/206160/) | ahill86 | CC0 1.0 |
| ice_splash（停用） | [Ice Cubes Poured Into Drink](https://freesound.org/people/Clearwavsound/sounds/527322/) | Clearwavsound | CC BY 3.0 |
| ice_splash（停用） | [Waterdrop falling on water surface](https://freesound.org/people/damarlo/sounds/736528/) | damarlo | CC0 1.0 |
| pickup_ice、ice_clack | [Ice moving in glass](https://freesound.org/people/Rvgerxini/sounds/464451/) | Rvgerxini | CC0 1.0 |
| pickup_fruit | [ApplesDroppingThudinaForest.wav](https://freesound.org/people/kvgarlic/sounds/149418/) | kvgarlic | CC0 1.0 |

晃杯与气泡水使用用户提供的两条 Freesound 录音。下列版本均由 `checks/cut_slosh.cjs` 离线处理成单声道 44.1 kHz、16 位 PCM。运行 `node checks/cut_slosh.cjs` 只生成四条晃杯声，另加 `--fizz` 只生成气泡水。通过 PATH 或环境变量 `FFMPEG` 指定 FFmpeg。游戏启动无需这些工具。

- scottemoil 的 `raw_foley/slosh_raw.wav` 为 48 kHz、24 位立体声。按 01–04 的顺序取原录音 34.20–35.10 秒、55.50–56.30 秒、45.50–46.50 秒、73.89–74.60 秒。合为单声道并做 220 Hz 一阶高通。每段使用 60 ms 淡入和 140 ms 淡出，按 EBU R128 将综合响度统一至 −32 LUFS。游戏内以 95%–105% 速度随机播放。四条录音已替换旧版 MovePotion 和合成晃水声，原供晃杯使用的 skim、swell、ripple 系列已移出正式目录。
- Idalize 的 `raw_foley/sparkling_fizz_01.wav` 取 7.08–11.48 秒制作注水细泡，两端 160 ms 等功率交叠。另取 20.91–21.29 秒、28.42–28.76 秒制作两段晃杯气泡，分别渐入渐出。三段均做 290 Hz 一阶高通、轻度高频柔化与增益调整。随游戏分享时保留作者、原作链接、许可链接及改动记录。若转为商业用途，需先替换这三段或另获授权。

滴水与软泥缸气泡由 `checks/cut_drops.cjs` 分别从 44.1 kHz 16 位、48 kHz 24 位立体声原件制作。合为单声道，修剪首尾，应用 220 Hz 一阶高通、5 ms 淡入和 8 ms 淡出，峰值调至 −3 dBFS，导出为 44.1 kHz、16 位 PCM。青柠果肉声 `pulp` 沿用原件。软泥缸的 `vat_pour` 已替换 `vat_trickle`，原 `vat_bubble_01` 保持不变。

冰块录音由 `checks/cut_ice.cjs` 从 44.1 kHz、24 位单声道原件切分。原始选区为落冰 0–1.9 秒、搅冰 1.9–4.0 秒、向冰上倒水 6.6–10.9 秒、含冰摇杯 8.7–11.0 秒。倒水和摇杯的选区按指定时间重叠。各片段仅修剪首尾静音，做 220 Hz 一阶高通、峰值调整及 8 ms 淡入淡出，保存为 44.1 kHz、16 位 PCM。搅冰两段仅由含冰杯中的吧勺搅动触发，独立播放，未绑定摇杯。原摇杯 `ice_shake_01–03` 停用，保留原始切片。空杯落冰、杯底撞击 `ice_clack` 和含冰倒水 `pour_over_ice` 仍沿用原件。

运行 `node checks/cut_contacts.cjs` 可从下列三条 24 位实录重制 11 个文件。统一转为单声道、44.1 kHz、16 位 PCM，做 200 Hz 一阶高通并将各段采样峰值归一到 −1.5 dBFS。由游戏单独补偿各变体响度。旧 `pour`、`ice_splash`、`vat_trickle` 和 `vat_bloop` 均不进入播放清单。

- `ice_mix_01.wav`（96 kHz 单声道）取 0.120–0.290 秒作入水，淡入 4 ms，淡出 20 ms。碰冰段在 0.830、1.211、1.343、1.565、1.900 秒切开，第二段轻收余响。
- `ice_wall_01.wav`（48 kHz 立体声）取 2.106–2.333、3.496–3.680、6.244–6.430、6.636–6.788 秒作侧壁碰撞。两组碰撞均淡入淡出 8 ms，随机调速 94%–106%。分享时保留作者、原作链接、许可与改动记录。商业使用前需另获授权或替换这四段侧壁声。
- `pour_01.wav`（44.1 kHz 单声道）取 0.350–1.230 秒作无冰倒水，末尾与开头等功率交叠 100 ms，播放时回到第 4410 帧，开关各渐变 40 ms。另取 0.350–0.672 秒作软泥缸倒水，淡入 35 ms、淡出 95 ms。

[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

## 代码

保留 tavern_v2/code 的玻璃与水柱着色器、共享采样、软泥缸着色器。按本步范围抽取 wave、piece、brew 的 OKLab 转换、cup_unit、cup_view、pour_view、audio、ground_shadows、prop_atlas 及 ooze_vat。以单杯坐标和连续液位替换旧场景状态。橡木抽屉复用 drawer_art.gd 中的图集分区与铜环支点。新工程运行时不加载原仓文件。
