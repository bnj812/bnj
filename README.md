# 塔防（Godot 4.7.2 · GDScript）

## 玩法
- 双击 `启动游戏.bat` 开玩（默认最大化窗口）
- 启动先进**主界面**（`scenes/menu.tscn`）：开始游戏 / 设置 / 退出
- 进游戏后：`F11` 全屏 / 还原，`R` 重开一局

## 主界面
- 场景 `scenes/menu.tscn`（项目主场景），脚本 `scripts/menu.gd`- 全屏暗色半透明背景（`Color(0,0,0,0.55)`）
- 中间竖排三个等宽按钮（320×60，`CenterContainer` 整体居中）：**开始游戏 / 设置 / 退出**
- 标题「塔防」在按钮上方，52px 字、带描边，标题与按钮之间留 44px 空
- 开始游戏 → `change_scene_to_file("res://scenes/main.tscn")`
- 设置 → 弹出设置面板（带半透明遮罩，再点一次收起）
- 退出 → `get_tree().quit()`
- 游戏里**右上角也有一个「设置」按钮**（在 HUD 里），点开的是同一个设置面板；打开时**暂停游戏**（`get_tree().paused = true`），关掉自动恢复

## 选关（菜单「开始游戏」之后）
场景 `scenes/level_select.tscn`（脚本 `scripts/level_select.gd`），中间横排两个 150×150 的方格：

| 格子 | 场景 | 内容 |
|---|---|---|
| 1 | `scenes/main.tscn` + `GameData.no_enemies = true` | 和第 2 关**完全一样**的地图、城堡、箭塔/炮楼、HUD，但**不刷敌人**（没有波次管理器） |
| 2 | `scenes/main.tscn` | 完整玩法（七波敌人） |

- 两关共用同一个游戏场景，只有 `GameData.no_enemies`（`game_data.gd` 的静态变量）不同；关卡 1 里 HUD 的波次显示「无敌人」
- 原来的空场景 `level1.tscn` 已删除
- 调试：`--level1`（直接以关卡 1 模式进游戏）

- 加/改关卡只改 `level_select.gd` 顶部的 `LEVELS` 数组（`label` + `scene`）
- 调试：`--level-check`（自动点第 2 关验证切换）

## 设置面板（菜单和游戏里共用 `scripts/settings_panel.gd`）
从上到下：标题「设置」→ 背景音乐滑块 → 音效滑块 → 伤害数字开关 → **关闭**按钮（点它收面板，再点菜单的「设置」也能开/关）。

- **两条总线分开**：`default_bus_layout.tres` 里 Master → Music / SFX；滑块分别控制 `AudioServer` 的 Music（bus 1）和 SFX（bus 2）音量，线性 0~1 换算成 dB（`linear_to_db`），拉到 0 会顺带静音
- **伤害数字开关**存成全局静态变量 `GameData.show_damage_numbers`（`game_data.gd`）
- 打怪冒数字前先看这个开关：`enemy.take_damage()` 里 `if GameData.show_damage_numbers: _spawn_damage_number(...)`，飘字脚本是 `scripts/damage_number.gd`

## 地图
- 一屏 **20 × 12 格**，每格 **64 px**（窗口 1280×768），路宽 **40 px**（和主城城门同宽）
- **三条独立进攻路线**，敌人按顺序轮流走，最后都走到主城脚下：
  - 左路：左边缘 → 沿左边上去 → 横穿顶部 → 停在城堡左侧
  - 右路：右边缘 → 沿右边上去 → 横穿顶部 → 停在城堡右侧
  - 下路：底部中间 → 绕一小圈 → 停在城门前
- 路线定义在 `main.gd` 的 `LANE_LEFT` / `LANE_RIGHT` / `LANE_BOTTOM`；拐弯半径 `TURN_RADIUS = 56`
- 道路用两个 `Line2D` 画（黑描边 42 / 土色路面 40），圆角接头
- 网格线很淡，是给你对齐格子用的（`map_view.gd` 里 `GRID` 调透明度）
- 画面**按窗口等比放大**（`stretch/aspect="keep"`），窗口拉多大整块画面就多大；留边填草地绿

## 主城
- 贴图：`assets/buildings/castle2.png`（原图自带透明背景）
- 大小：`main.gd` 顶部 `CASTLE_WIDTH`；位置：`CASTLE_BOTTOM`（贴图底边中点，现在是 `(640, 380)`）
- 血量：`scripts/game_data.gd` 里的 `CASTLE_HP = 100`
- **一段式血条**：左上角 ProgressBar，没有分段刻度，血条上写「主城 100 / 100」

## 箭塔（六座固定炮位）
位置写在 `main.gd` 的 `TOWER_POSITIONS`，按你图上标的六个红框换算：

| # | 位置 | 坐标 |
|---|---|---|
| 1 | 左墙中部 | (458, 178) |
| 2 | 左下，旗子旁 | (545, 253) |
| 3 | 右下，屋顶右侧 | (736, 261) |
| 4 | 右上角 | (812, 84) |
| 5 | 右墙中部 | (823, 183) |
| 6 | 左上角 | (472, 65) |

- 数值：射程 **170**、伤害 **3**、冷却 **0.8 秒**（`scripts/tower.gd` 顶部）
- 选目标：射程内「离主城最近」的敌人（按 `enemy.remaining` 排）
- 开火生成追踪箭（`scripts/bullet.gd`），命中后走 `enemy.take_damage`，所以藤盾兵的 0.5 受伤倍率生效
- 塔画在 `z_index = 4`，压在主城贴图上面
- **攻击范围**：每座塔挂一个子节点（`scripts/range_ring.gd`），用 `_draw` 画 `Color(1,1,1,0.35)` 细线、线宽 2、半径 = `attack_range`，**默认 `visible = false`**
  - 点塔：只显示这一座塔的圈（塔上挂了 `Area2D`，`input_pickable = true`，`_input_event` 里发 `range_selected` 信号）
  - 点空地：全部隐藏
  - 另外 `main._unhandled_input` 里还有一层"距离命中"兜底，即使关掉物理拾取也能点中
  - 需要项目设置 `physics/common/enable_object_picking=true`（已加）

## 炮楼（两座）
位置：`main.gd` 的 `CANNON_POSITIONS` = `(452, 258)` / `(818, 267)`（城堡左右两侧城墙下段）

- 数值：射程 **260**、伤害 **8**、冷却 **1.3 秒**（`CANNON_CONFIG`）
- 外观：石座 + 深红塔身 + 跟随目标的粗炮管，比箭塔大一圈（`radius = 18`）
- 炮弹比箭慢（420 px/s），单发伤害是箭塔的 2.7 倍
- **炮弹不追踪**：出膛时按目标当时的位置定死方向，之后直线飞（`bullet.homing = false`），只有 14px 命中半径内撞到敌人才算命中，所以打移动目标会偏

## 升级
倍率一律**累乘**，不写死每级绝对值（`tower.apply_level()`）。

**箭塔（蓝色，3 级，价 60 / 120）**
- 1→2：伤害 ×1.4、攻速 ×1.15
- 2→3：伤害 ×1.3、射程 ×1.15

**炮楼（红色，4 级，价 80 / 160 / 320）**
- 1→2：伤害 ×1.3、射程 ×1.15；解锁**落点引信**——炮弹到落点时若目标已死或没打中，就停在落点，3 秒后范围爆炸（`Area2D` 判定，半径 90，范围内所有敌人受伤）
- 2→3：伤害 ×1.3、攻速 ×1.2（`cooldown /= 1.2`）
- 3→4：攻速再 ×1.2、**射程全图**（`MAP_RANGE = 2000`）、炮弹**带追踪**（目标中途死了就飞到最后落点，同样引信 3 秒后爆炸）

**面板**
- 点任意塔弹出：标题（箭塔 / 炮楼）、等级、伤害、射程、升级价
- 钱不够 → 按钮 `disabled` 变灰；满级 → 按钮隐藏
- 箭塔满级 3、炮楼满级 4

## 攻城（敌人到城下后）
- 敌人走到路线终点**不会消失**，站定后持续输出攻城伤害（`enemy.sieging`）
- 攻城的兵会提到 `z_index = 4`，画在城堡前面，不会被城墙挡住
- 主城血量归零 → **失败**：显示「主城被攻破」，停止出怪，按 `R` 重开
- 七波全部清空且主城还在 → **胜利**：显示「七波清空，主城守住了！」，按 `R` 再来一局
- 判定在 `main.gd` 的 `_win()` / `_lose()`，`game_over` 之后不再扣血、不再出怪

## 兵种与波次（表驱动）
全局表在 `scripts/game_data.gd`（`class_name GameData`）：

```gdscript
const CASTLE_HP := 100.0

const UNIT_TYPES := {
	"散兵":   {"hp": 3.0,  "speed": 63.0, "gold": 5,  "attack": 1.0, "damage_scale": 1.0, "tex": ..., "height": 46.0},
	"藤盾兵": {"hp": 8.0,  "speed": 40.0, "gold": 15, "attack": 2.0, "damage_scale": 0.5, "tex": ..., "height": 50.0},
	"头目":   {"hp": 20.0, "speed": 30.0, "gold": 40, "attack": 6.0, "damage_scale": 1.0, "tex": ..., "height": 54.0},
}

const WAVES := [
	{"散兵": 15},
	{"散兵": 18, "藤盾兵": 3},
	{"散兵": 21, "藤盾兵": 5},
	{"散兵": 24, "藤盾兵": 7},
	{"散兵": 27, "藤盾兵": 8},
	{"散兵": 30, "藤盾兵": 9, "头目": 1},
	{"散兵": 36, "藤盾兵": 12, "头目": 2},
]
```

| 兵种 | 血量 | 移速 | 攻城伤害 | 特殊 |
|---|---|---|---|---|
| 散兵 | 3 | 63 | 1.0 /秒 | — |
| 藤盾兵 | 8 | 40 | 2.0 /秒 | 受伤害减半（`damage_scale = 0.5`） |
| 头目 | 20 | 30 | 6.0 /秒 | — |

- `WaveManager` 启动时读 `GameData.WAVES`，把每波的 `{兵种: 数量}` 展开成出怪队列（没有 if 分支）
- 每 **1 秒**放一只；一波的兵全部到达城下后等 **3 秒**开下一波；七波依次跑完
- 加兵种 / 改数量只改表；三种兵共用三张贴图（tier1/2/3）
- 出怪按顺序轮流走三条路（`spawned % paths.size()`）
- 敌人贴图拆成三层：`tierN_body.png`（躯干，含剑）/ `tierN_legL.png` / `tierN_legR.png`（左右腿）
- 走路动画：两条腿绕胯部交替摆动（`LEG_SWING = 0.16` 弧度）+ 身体轻微起伏，节奏跟速度走；到城下停腿
- 拆图规则：腰线 = 高度 68%，分腿线 = 宽度 52%；剑是灰色像素，从腿层里抠掉、由 body 层盖回去
- 没有分层图时自动退化为整张单图；被打时闪白，按水平移动方向自动翻转

## 代码结构
| 文件 | 作用 |
|---|---|
| `scripts/main.gd` | 主控：地图、道路、路径、主城、波次接线、攻城结算 |
| `scripts/map_view.gd` | 只画地面和网格（纯 `_draw`） |
| `scripts/enemy.gd` | `PathFollow2D` 敌人：血量、速度、分层走路动画、到城下转为攻城 |
| `scripts/wave_manager.gd` | 波次：读表 → 出怪队列 → 每 1 秒一只 → 清空等 3 秒 |
| `scripts/tower.gd` | 塔：箭塔 / 炮楼共用，选最近主城的敌人，发射追踪箭或炮弹 |
| `scripts/bullet.gd` | 追踪箭 / 炮弹：命中扣血 |
| `scripts/range_ring.gd` | 攻击范围圆环（画在城堡下面） |
| `scripts/hud.gd` | 主城血条 / 波次 / 横幅 / 失败遮罩 |
| `scripts/game_data.gd` | **全局表**：`CASTLE_HP` + `UNIT_TYPES` + `WAVES` |

调数值优先改 `scripts/game_data.gd`。

## 调试参数
```powershell
$env:APPDATA = "D:\godot\.godot-home"
$G = "D:\godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"

& $G --path . res://scenes/main.tscn -- --sim      # 直接进游戏场景跑模拟
& $G --path . res://scenes/main.tscn -- --shot     # 游戏画面截图 → shot_frame.png
& $G --path . -- --shot                            # 主界面截图 → menu_shot.png
& $G --path . -- --shot --settings-open            # 带设置面板的主界面截图
& $G --path . -- --menu-check                      # 自检：设置面板 / 总线音量 / 伤害数字开关 / 切场景
& $G --headless --path . res://scenes/main.tscn -- --damage-check  # 自检：伤害飘字开关是否生效
& $G --headless --path . res://scenes/main.tscn -- --unit-check    # 打印三种兵从表里解析出的属性
& $G --path . res://scenes/main.tscn -- --fs-check                 # 校验 F11 全屏切换
```






