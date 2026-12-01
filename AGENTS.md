# AGENTS.md — KingsLife 项目开发与架构规范

## 1. 项目概况与技术栈
- **游戏类型**：HD-2D 像素风古风模拟经营（《逸剑风云决》视觉质感 + 《皇帝成长计划》治国内核）。
- **引擎版本**：Godot 4.7.2.stable (Steam)，渲染后端为 **Forward+**。
- **编程语言**：GDScript（禁止混用 C# 或 Godot 3.x 废弃语法）。
- **核心原则**：**逻辑与数据彻底分离、节点模块化、UI 与核心状态通过信号解耦**。

---

## 2. 目录结构规范
所有新增文件必须严格归类，禁止在项目根目录堆积散落脚本或场景：

```text
res://
├── scenes/               # 场景文件（.tscn），按模块分子目录（如 ui/、world/）
├── scripts/              # 业务脚本（.gd），与 scenes/ 结构尽量对应
│   ├── autoload/         # 全局单例（如 game_state.gd、event_manager.gd）
│   ├── systems/          # 纯逻辑/数值计算模块（不强依赖特定 3D 节点）
│   └── ui/               # UI 面板交互脚本
├── data/                 # 游戏配置数据（JSON），存放奏折、事件、官员、数值表
└── assets/               # 外部美术、音效、字体资源（禁止在代码里引用不存在的资产路径）
3. 核心架构与解耦原则
全局状态单一事实来源（Single Source of Truth）

核心王朝数据（年、月、国库、粮草、民心、兵力、官员状态、历史记录等）统一由 res://scripts/autoload/game_state.gd（Autoload 名：GameState）维护。

UI 面板和 3D 场景禁止直接篡改 GameState 的底层字段，必须调用 GameState 提供的公开方法（如 apply_effects(effects: Dictionary)、next_turn()），由 GameState 统一做边界钳制（clamp）并派发信号（如 state_changed、turn_advanced）。

信号向上，调用向下（Call Down, Signal Up）

父节点可以直接调用子节点方法；子节点严禁使用 get_parent().get_parent() 硬编码向上访问，必须通过定义并触发 signal 通知上层或通过 Autoload 通信。

彻底的数据驱动（Data-Driven）

严禁将奏折文本、随机事件、大臣名单、选项效果硬编码在 .gd 脚本里。

所有内容配置统一存放在 res://data/*.json 中，脚本只负责加载、解析、条件判定和通用渲染。

JSON 解析必须做好空值与字段缺失兜底，避免因单条配置缺字段导致游戏崩溃。

4. GDScript 4.7.2 编码规范
强制静态类型：所有变量、函数参数和返回值必须显式声明类型（例如 var treasury: int = 1000、func next_turn() -> void:），数组尽可能使用类型化数组（如 Array[Dictionary] 或 Array[String]）。

“禁止在 const 常量初始化中使用 PackedStringArray(...) 等构造函数，统一使用字面量 Array[String]”

禁止使用 Godot 3 废弃写法：

使用 await 代替 yield。

使用 signal_name.emit(...) 和 signal_name.connect(...) 代替旧的字符串连接方式。

使用 Node3D、CharacterBody3D、StandardMaterial3D，禁止出现 Spatial、KinematicBody 等旧类名。

节点引用规范：

优先使用 @onready var label: Label = %UniqueNodeName（Scene Unique Name）或明确路径，禁止在 _process() 中反复调用 get_node()。

命名风格：

文件名、目录名、变量名、函数名、信号名：snake_case。

类名（class_name）、节点名：PascalCase。

常量：CONSTANT_CASE。

5. 场景文件（.tscn）与资源安全规则
谨慎手改大型 .tscn：修改 .tscn 时严禁破坏现有的 ext_resource、sub_resource ID 映射和 uid:// 引用。若改动结构复杂，优先拆分为独立的小型子场景（如单独的 memorial_popup.tscn）再通过代码或主场景实例化挂载。

禁止悬空资源引用：在没有实际导入 .png / .ogg / .ttf 文件之前，绝对不要在代码或 .tscn 中 preload() / load() 不存在的路径。占位像素贴图统一通过 Image.create(...) + ImageTexture.create_from_image(...) 在代码中动态生成。

保护现有入口：除非明确要求，不要修改 project.godot 中的主场景路径（run/main_scene）以及已注册的 Autoload，不要删除已调优好的 Camera3D、WorldEnvironment 与灯光节点。

6. HD-2D 视觉与 UI 约定
像素清晰度：所有像素纹理与 Sprite3D 必须保持 Nearest 纹理过滤，禁止开启模糊过滤。

2D 像素纸片人规范：3D 场景中的像素角色使用 Sprite3D，默认开启 shaded = true、alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD（或 OPAQUE_PREPASS）以正常接收光照和投射阴影；注意结合摄像机俯角做透视比例补偿，避免人物发扁。

UI 自适应：所有 Control UI 节点必须挂载在 CanvasLayer 下，合理配置 Anchors 与 Container（PanelContainer、VBoxContainer、HBoxContainer），确保在不同窗口分辨率下不重叠、不裁切。

7. 任务交付前自检清单
每次完成代码或场景修改后，Agent 必须完成以下检查再回复：

核对所有新建和修改的 .gd 脚本，确保无语法错误、无未声明变量、无类型不匹配。

核对所有脚本中的节点路径与 .tscn 实际节点树完全一致。

核对所有 res://data/*.json 文件为合法 JSON 格式（无多余尾逗号、引号闭合）。

回复时简要列出：新增/修改的文件清单、核心改动说明，以及需要用户在 Godot 编辑器按 F5 验证的具体行为。