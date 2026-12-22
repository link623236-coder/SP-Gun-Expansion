extends Node
## SpKs23 — KS-23 霰弹枪 / 23×75mmR 弹药模组（原版 Standard Procedures 与 SPMod 环境通用）
##
## 机制：纯运行时注册 + 场景补丁，通过 project.binary 的标准 autoload 挂载，不改写任何原版脚本，也不替换原版武器。
##   1. 以原版泵动霰弹枪 SHOTGUN（id = "izh"，weapon_single_action.gd）为模板，克隆出全新的独立物品
##      "ks23"（武器）与三种弹药盒，注册进 Globals.object_list；原版 izh / magazine_izh 完全不动。
##        - 可见网格换成 KS-23 低模（保留骨骼 pump_02：随 anim_slide_manager 的 blend_position 后拉/复进）；
##        - 弹容 6，默认弹 10 弹丸、单弹丸伤害倍率 4.0、散布 2.0°；弹丸超过 8m 后伤害按平方曲线快速衰减（8m→12m 归零）；
##        - 武器脚本换成 ks23_weapon.gd（继承原版 weapon_single_action.gd），按当前装填的弹种切换参数。
##   2. 三种弹药盒（各 6 / 6 / 3 发，盒内 23mm 弹壳数量与盒模型对应）：
##        - magazine_ks23       "23×75mmR 鹿弹"：黄色弹壳，默认鹿弹（6 发/盒）
##        - magazine_ks23_gray  "23×75mmR 低致命弹"：灰色弹壳，低致命弹（8 弹丸，套用原版 OSA 弹药 TRAUMATIC 逻辑，仅晕眩不致伤，6 发/盒）
##        - magazine_ks23_flash "23×75mmR 闪光弹"：橙色弹壳，闪光弹（3 发/盒；枪口正前方 135° 锥形致盲，5s，戴防毒面具 2s）
##   3. 购买界面适配：
##        - 人质模式：警方 400P 档（kit_listing3，cost=400）刷新时，主机按 KS23_400_CHANCE（默认 1/3）概率把警方侧
##          换成 KS-23 套装（职业名「KS-23 霰弹枪手」），并广播给警方客户端；未命中时保留原版 400P 套装。
##        - 团队死斗 / 人质练习：每回合 4 张免费卡的警方侧各自按概率变成 KS-23 套装；若同时装有 SpPkm
##          （机枪手），等它先处理，剩余机会对半分，保证两者各约 1/3；同一次刷新里 KS-23 最多占 1 张卡。
##        - 竞技场（全员匪方）：每回合 4 张免费卡随机出 KS-23 套装；若装有 SpPsg1 / SpPkm 则由它们优先，
##          本模组只处理未被占用的卡（合并版扩展包里由 SpPsg1 统一四路掷骰后回调 sp_arena_apply_slot）。
##   4. 所有补丁在节点进入场景树时按 id 识别并挂接，原版 izh 与 magazine_izh 的场景与数据保持原样。

const MOD_VERSION := "1.8.0"
const MOD_ID := "sp_ks23"

const KS23_GLB := "res://mods/sp_ks23/ks23.glb"
const WEAPON_SCRIPT := "res://mods/sp_ks23/ks23_weapon.gd"
const BULLET_SCRIPT := "res://mods/sp_ks23/ks23_bullet.gd"

const WEAPON_ID := "ks23"
const MAG_ID := "magazine_ks23"
const MAG_GRAY_ID := "magazine_ks23_gray"
const MAG_FLASH_ID := "magazine_ks23_flash"
const BASE_WEAPON_SCENE := "res://objects/items/weapons/weapon_izh.tscn"
const BASE_MAG_SCENE := "res://objects/items/magazines/magazine_izh.tscn"

## 物品显示信息
const WEAPON_NAME := "KS-23"
const WEAPON_DESC := "发射 23×75mmR 弹药的泵动式霰弹枪。"
const MAG_NAME := "23×75mmR"
const MAG_DESC := "一盒 23×75mmR 鹿弹（6 发）。"

## 武器数值（以原版 izh 为基准只改这几项；默认弹）
const BULLETS_PER_SHOT := 10          # 原版 12
const MAX_BULLETS := 3                # 弹容固定 3 发（无论装填哪种弹药）；弹药盒仍为 6 / 6 / 3 发
const BULLET_DAMAGE_MULTIPLIER := 4.0 # 原版 1.6；8m 内 10 弹丸对胸口/头部稳定致死（超过 8m 由 ks23_bullet.gd 快速衰减）
const BULLET_SPREAD := 2.0            # 原版 3.5；KS-23 为线膛霰弹枪，收束更紧，保证 8m 命中率
## 其余沿用原版 izh 的数值（换脚本会丢失场景里保存的导出值，因此显式写回）
const BULLET_VELOCITY := 90.0
const RECOIL := 15.0
const FIRING_SPEED := 0.5
const CHAMBERING_SPEED := 0.5
const MAG_INSERT_SPEED := 0.3
const MUZZLE_FLASH := "muzzle_flash_izh"

## KS-23 模型挂载变换：武器根节点局部系（+X 右、+Y 枪口、+Z 上）
## 模型原始坐标：+X 枪口、+Y 上、+Z 枪身右侧，全长约 1161 单位；缩放 0.00082 后枪口对齐原版 muzzle_point
const MODEL_SCALE := 0.00082
const MODEL_BASIS := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
const MODEL_OFFSET := Vector3(0.0, 0.196, 0.012)
## 泵动：pump_02 骨骼沿模型 -X（向后）平移，行程 89.3 模型单位（约 73mm，取 pump_end_07 骨骼长度）
const PUMP_BONE := "pump_02"
const PUMP_STROKE := 89.3

## 第一人称左手握持点：按原版 izh 的"握点相对前护木"关系换算到 KS-23 pump_02 护木（根坐标系 bbox x±0.025、y 0.175..0.534、z 0.017..0.09）：
## 原版 izh 握点 (-0.0949,0.2471,0.0187) 位于护木下沿下方约 3mm、枪身中心左侧约 9.5cm（手腕原点在护木左下方，手掌伸向护木）
const OFFHAND_POS := Vector3(-0.085, 0.365, 0.014)
## 抛壳口：机匣右侧
const EJECTION_POS := Vector3(0.024, 0.245, 0.060)
const EJECTION_ROT := Vector3(0.0, 1.570796, 0.0)

## ---- 三种弹药盒 ----
## 弹盒内 23mm 弹壳摆位：AmmoIzh2 局部坐标系（+Y 向上）。按盒体网格实测内壁留足安全间隙，杜绝穿模：
##   · 开口托盘内腔 x∈[0.029,0.063]（宽 34mm）、z∈[-0.039,0.037]（长 76mm）、底板 y≈-0.042、托盘挡板/盒壁顶缘 y≈0.015
##   · 弹壳缩放 0.90：半径 12.33mm（2r=24.66mm）、高 67.5mm；立于底板（底 -0.0413）时顶 0.0262（与 12 号霰弹一致，高出盒沿可见）
##   · 托盘可见列 1 列 × 3 行：x=0.046（左右各留 4.7mm 间隙），z=-0.026/-0.001/0.024（行距 25mm > 直径 24.66mm，互不穿插）
##   · 6 发盒多出的 3 发放在盒盖下方后舱（x=0.010，z 同上）：x 范围 [-0.0023,0.0223] 避开 x≤-0.009 的内折页与
##     x≥0.025 的中隔板，顶部 0.0262 远低于外盖 0.052，同样不穿模
const SHELL_SCALE := 0.90
const SHELL_BOTTOM_Y := -0.042
const SHELL_ROW_Z := [-0.026, -0.001, 0.024]
const SHELL_TRAY_X := 0.046
const SHELL_BACK_X := 0.010
const SHELL_POS_3 := [
	Vector2(0.046, -0.026), Vector2(0.046, -0.001), Vector2(0.046, 0.024),
]
const SHELL_POS_6 := [
	Vector2(0.010, -0.026), Vector2(0.010, -0.001), Vector2(0.010, 0.024),
	Vector2(0.046, -0.026), Vector2(0.046, -0.001), Vector2(0.046, 0.024),
]
const AMMO_TYPES := {
	"magazine_ks23": {
		"name": "23×75mmR 鹿弹",
		"desc": "一盒 23×75mmR 鹿弹（6 发）。",
		"rounds": 6,
		"shell": "res://mods/sp_ks23/shell23.glb",
		"label": "res://mods/sp_ks23/ks23_label.png",
		"slots": SHELL_POS_6,
	},
	"magazine_ks23_gray": {
		"name": "23×75mmR 低致命弹",
		"desc": "一盒 23×75mmR 低致命弹（6 发，每发 8 弹丸，仅造成晕眩，不会致命）。",
		"rounds": 6,
		"shell": "res://mods/sp_ks23/shell23_gray.glb",
		"label": "res://mods/sp_ks23/ks23_label_gray.png",
		"slots": SHELL_POS_6,
	},
	"magazine_ks23_flash": {
		"name": "23×75mmR 闪光弹",
		"desc": "一盒 23×75mmR 闪光弹（3 发；枪口正前方 135° 范围内致盲 5 秒，戴防毒面具时 2 秒）。",
		"rounds": 3,
		"shell": "res://mods/sp_ks23/shell23_flash.glb",
		"label": "res://mods/sp_ks23/ks23_label_flash.png",
		"slots": SHELL_POS_3,
	},
}

## ---- 购买界面适配 ----
## 人质模式警方 400P 档（kit_listing3，slot=2，cost=400）
const KS23_400_SLOT := 2
const KS23_400_COST := 400
const KS23_400_CHANCE := 1.0 / 3.0    # v1.7.0：警方 400P 档约 1/3 刷成 KS-23（其余保留原版 400P 套装，原版枪械可正常刷新）；设为 1.0 则必出
## 团队死斗 / 人质练习 / 竞技场 免费卡概率与延迟帧
const KS23_FREE_CHANCE := 1.0 / 3.0
const KS23_ARENA_CHANCE := 1.0 / 3.0
const KS23_FREE_DELAY := 2      # 免费卡：先让其它同时适配警方侧的模组（SpPkm）处理
const KS23_ARENA_DELAY := 3     # 竞技场：先让 SpPsg1 / SpPkm 处理
## 套装信息
const KS23_KIT_NAME := "KS-23 霰弹枪手"
const KS23_KIT_DESC := "以 KS-23 泵动式霰弹枪为主武器的近距离突击套装。"
## 警方侧可选弹种配置（购买卡片上 ◀ ▶ 切换，仿照 SVD 原版/1P78 瞄具版的切换交互）
const KS23_PRESETS := [
	{"name": "配置 1", "lines": ["2 盒鹿弹", "1 盒低致命弹", "1 盒闪光弹"], "mags": [MAG_ID, MAG_ID, MAG_GRAY_ID, MAG_FLASH_ID]},
	{"name": "配置 2", "lines": ["1 盒鹿弹", "2 盒低致命弹", "1 盒闪光弹"], "mags": [MAG_ID, MAG_GRAY_ID, MAG_GRAY_ID, MAG_FLASH_ID]},
	{"name": "配置 3", "lines": ["3 盒鹿弹", "1 盒闪光弹"], "mags": [MAG_ID, MAG_ID, MAG_ID, MAG_FLASH_ID]},
	{"name": "配置 4", "lines": ["3 盒低致命弹", "1 盒闪光弹"], "mags": [MAG_GRAY_ID, MAG_GRAY_ID, MAG_GRAY_ID, MAG_FLASH_ID]},
	{"name": "配置 5", "lines": ["2 盒闪光弹"], "mags": [MAG_FLASH_ID, MAG_FLASH_ID]},
]
## 开发者菜单（自由模式）里额外追加的弹药盒入口；SpKs23 注册的弹药盒在 "magazine" 组内，
## 原版 SpawnableListing.setup 会把它们从开发者菜单隐藏，这里单独追加按钮便于测试
const ADMIN_EXTRA_ITEMS := [MAG_GRAY_ID, MAG_FLASH_ID]
const ADMIN_MENU_BOX_PATH := "main/ScrollContainer/spawnable_item_box"
const SPAWNABLE_LISTING_SCENE := "res://levels/gamemodes/listings/spawnable_listing.tscn"
const PRESET_ARROW_BAR_H := 38.0
const PRESET_BAR_GAP := 46.0
const PRESET_PANEL_H := 132.0
const PRESET_CARD_W := 232.0
## v1.6.0 商店布局：4 张购买卡片统一缩小到 CARD_SCALE（保持中心），下方预设/配件描述面板上移到卡片底下方
const CARD_SCALE := 0.86
const CARD_BASE_W := 232.0
const CARD_BASE_H := 368.0
const PRESET_PANEL_GAP := 8.0

const LOG_PREFIX := "[SpKs23] "

var _globals: Node = null
var _net: Node = null
var _ks23_scene: PackedScene = null
var _shell_meshes: Dictionary = {}   # glb path -> Mesh
var _label_mats: Dictionary = {}     # png path -> StandardMaterial3D
var _box_mesh: ArrayMesh = null
var _guns: Dictionary = {}
var _mags: Dictionary = {}
var _stats := {"weapon": 0, "mag": 0, "fail": 0}

# 子弹脚本替换（默认霰弹 8m 外距离衰减）
var _bullet_script: Script = null
var _bullet_spawner: Node = null

# 购买界面状态
var _gm: Node = null
var _seen: Dictionary = {}      # slot -> 上次处理过的(对应阵营) loadout 字典引用
var _pending: Dictionary = {}   # slot -> {pair, lo, due, mode}

# 警方侧弹种配置（预设）切换：slot -> 预设下标（0..4）；主机权威并广播
var _preset_slot: Dictionary = {}
# 弹种配置切换 UI：slot -> {layer, bar, arrow_l, arrow_r, label, panel, body, key}
var _preset_ui: Dictionary = {}
var _preset_bm: Node = null
var _preset_panel: Node = null
var _admin_menus: Array = []    # 已追加过弹药盒按钮的开发者菜单节点（休眠时移除按钮）


func _log(s: String) -> void:
	print(LOG_PREFIX + s)


func _ready() -> void:
	_globals = get_node_or_null("/root/Globals")
	if _globals == null:
		await get_tree().process_frame
		_globals = get_node_or_null("/root/Globals")
	if _globals == null:
		push_error(LOG_PREFIX + "Globals autoload missing")
		return
	_net = get_node_or_null("/root/Network")
	_bullet_script = load(BULLET_SCRIPT)
	_load_assets()
	set_process(false)   # 默认休眠：等 SPMod 回调 / 无 SPMod 时由 _activate() 打开
	_spmod_setup()


# SPMod 回调 true 时启用：注册 ks23 与三种弹药盒、挂接子弹生成器 / 开发者菜单 / 购买菜单
func _activate() -> void:
	if _mod_active:
		return
	_mod_active = true
	_stats = {"weapon": 0, "mag": 0, "fail": 0}
	if not _register_items():
		_mod_active = false
		return
	set_process(true)
	var tree := get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_on_node_added):
			tree.node_added.connect(_on_node_added)
		_scan(tree.root)
		for i in 3:
			await tree.create_timer(0.4).timeout
			if not is_inside_tree() or not _mod_active:
				return
			_scan(tree.root)
	_log("v%s ready (weapon_items=%d, magazines=%d, fails=%d)" % [MOD_VERSION, _stats["weapon"], _stats["mag"], _stats["fail"]])


# SPMod 回调 false 时休眠：撤销注册、断开钩子并释放 UI，恢复成「没有装」的状态
func _deactivate() -> void:
	if not _mod_active:
		return
	_mod_active = false
	set_process(false)
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	if _bullet_spawner != null and is_instance_valid(_bullet_spawner):
		if _bullet_spawner.child_entered_tree.is_connected(_on_bullet_spawner_child):
			_bullet_spawner.child_entered_tree.disconnect(_on_bullet_spawner_child)
	_bullet_spawner = null
	for menu in _admin_menus:
		if menu == null or not is_instance_valid(menu):
			continue
		var box = menu.get_node_or_null(ADMIN_MENU_BOX_PATH)
		if box != null:
			for c in box.get_children():
				if c is Button and not c.is_queued_for_deletion():
					var kws = c.get("keywords")
					if kws != null and kws is Array:
						for id_v in ADMIN_EXTRA_ITEMS:
							if (kws as Array).has(String(id_v)):
								c.queue_free()
								break
		if menu.has_meta("sp_ks23_items_added"):
			menu.remove_meta("sp_ks23_items_added")
	_admin_menus.clear()
	var g := _globals if (_globals != null and is_instance_valid(_globals)) else get_node_or_null("/root/Globals")
	if g != null:
		var ol = g.get("object_list")
		if ol != null and ol is Dictionary:
			(ol as Dictionary).erase(WEAPON_ID)
			for sid in AMMO_TYPES:
				(ol as Dictionary).erase(String(sid))
	_reset_preset_ui()
	_seen.clear()
	_pending.clear()
	_preset_slot.clear()
	_gm = null
	_log("deactivated (dormant)")


# ====================================================================================================
# 资源加载
# ====================================================================================================
func _load_assets() -> void:
	_ks23_scene = _load_glb_scene(KS23_GLB)
	if _ks23_scene == null:
		push_error(LOG_PREFIX + "failed to load KS-23 model: " + KS23_GLB)
	for sid in AMMO_TYPES:
		var def: Dictionary = AMMO_TYPES[sid]
		var sp := String(def["shell"])
		if not _shell_meshes.has(sp):
			var m := _load_glb_mesh(sp)
			if m == null:
				push_error(LOG_PREFIX + "failed to load 23mm shell model: " + sp)
			_shell_meshes[sp] = m
		var lp := String(def["label"])
		if not _label_mats.has(lp):
			var lm := _make_label_material(lp)
			if lm == null:
				push_error(LOG_PREFIX + "failed to load label texture: " + lp)
			_label_mats[lp] = lm
	_box_mesh = _extract_box_mesh()
	if _box_mesh == null:
		push_error(LOG_PREFIX + "failed to extract ammo box mesh")


func _load_glb_scene(path: String) -> PackedScene:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		push_error(LOG_PREFIX + "append_from_file failed: %s err=%d" % [path, err])
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null:
		push_error(LOG_PREFIX + "generate_scene failed: " + path)
		return null
	var ps := PackedScene.new()
	var perr: int = ps.pack(scn)
	scn.free()
	if perr != OK:
		push_error(LOG_PREFIX + "pack failed for %s err=%d" % [path, perr])
		return null
	return ps


## 取 GLB 内嵌网格本身（模型局部坐标，+Z 为弹壳轴向、底面在原点）；不保留 Sketchfab 的外层旋转节点
func _load_glb_mesh(path: String) -> Mesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		push_error(LOG_PREFIX + "append_from_file failed: %s err=%d" % [path, err])
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null:
		return null
	var out: Mesh = null
	var stack: Array = [scn]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			out = (n as MeshInstance3D).mesh
			break
		for c in n.get_children():
			stack.append(c)
	scn.free()
	return out


func _make_label_material(path: String) -> StandardMaterial3D:
	if not FileAccess.file_exists(path):
		push_error(LOG_PREFIX + "label png missing: " + path)
		return null
	var img := Image.load_from_file(path)
	if img == null:
		push_error(LOG_PREFIX + "label png decode failed: " + path)
		return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.resource_name = "ks23_label"
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, 1)
	m.metallic = 0.0
	m.roughness = 0.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


## 从原版满盒 ammo_izh.obj（surface 0 塑料弹壳、1 金属底火、2 纸盒+标签）中取出纸盒 surface，
## 单独构成新网格，供 _patch_mag_root 替换弹药盒满盒的可见网格（盒内弹壳由 23mm 弹壳按发数摆放）
func _extract_box_mesh() -> ArrayMesh:
	var ps = load(BASE_MAG_SCENE)
	if ps == null:
		return null
	var inst = ps.instantiate()
	var src: MeshInstance3D = inst.get_node_or_null("AmmoIzh2") if inst != null else null
	if src == null or src.mesh == null:
		if inst != null:
			inst.free()
		return null
	var sm: Mesh = src.mesh
	var pick := -1
	for si in sm.get_surface_count():
		var arr: Array = sm.surface_get_arrays(si)
		var vcount: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if si == sm.get_surface_count() - 1 and vcount == 96:
			pick = si
	if pick < 0:
		pick = sm.get_surface_count() - 1
	var arrays: Array = sm.surface_get_arrays(pick)
	var out := ArrayMesh.new()
	out.resource_name = "ks23_ammo_box"
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	inst.free()
	return out


## 换脚本后丢失的 izh 原始导出值：逐项写回（默认弹的完整基准）
func _apply_weapon_base(obj: Object) -> void:
	obj.set("bullet_velocity", BULLET_VELOCITY)
	obj.set("recoil", RECOIL)
	obj.set("firing_speed", FIRING_SPEED)
	obj.set("chambering_speed", CHAMBERING_SPEED)
	obj.set("mag_insert_speed", MAG_INSERT_SPEED)
	obj.set("muzzle_flash_effect", MUZZLE_FLASH)
	obj.set("bullet_casing_effect_override", "")
	if "automatic" in obj:
		obj.set("automatic", false)
	if "non_pump_rack" in obj:
		obj.set("non_pump_rack", false)


func _set_valid_mags(obj: Object) -> void:
	var vm: Array[String] = [MAG_ID]
	obj.set("valid_magazine_ids", vm)

# ====================================================================================================
# 注册新物品：Globals.object_list["ks23"] + 三种 magazine_*（不触碰原版 izh / magazine_izh）
# ====================================================================================================
func _register_items() -> bool:
	var g := _globals
	if g == null:
		return false
	var obj_list = g.get("object_list")
	if obj_list == null or not (obj_list is Dictionary):
		push_error(LOG_PREFIX + "Globals.object_list missing")
		return false
	var d: Dictionary = obj_list
	var ok_w := _register_weapon(d)
	var ok_m := _register_magazines(d)
	return ok_w or ok_m > 0


func _register_weapon(d: Dictionary) -> bool:
	var base = load(BASE_WEAPON_SCENE)
	if base == null:
		push_error(LOG_PREFIX + "base weapon scene missing: " + BASE_WEAPON_SCENE)
		return false
	var inst = base.instantiate()
	if inst == null:
		return false
	# 换成 ks23_weapon.gd（继承原版 weapon_single_action.gd）。set_script 会把脚本变量重置为默认值，
	# 因此先快照原版 izh 场景里保存的脚本属性（use_offhand / holding_offset / holding_aim_offset / twist /
	# carry_mass / inventory_size / icon_type / holster_point_path / recoil 等），换完脚本后原样恢复；
	# 否则 use_offhand=false 会让左手不托枪变成单手持枪、持枪偏移归零导致枪身漂移
	var wscript = load(WEAPON_SCRIPT)
	if wscript != null:
		var saved_props := {}
		for p in inst.get_property_list():
			if (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				saved_props[p.name] = inst.get(p.name)
		inst.set_script(wscript)
		for k in saved_props.keys():
			inst.set(k, saved_props[k])
	else:
		push_error(LOG_PREFIX + "weapon script missing: " + WEAPON_SCRIPT)
	inst.set("id", WEAPON_ID)
	inst.set("inventory_name", WEAPON_NAME)
	inst.set("description", WEAPON_DESC)
	inst.set("max_bullets", MAX_BULLETS)
	inst.set("bullets_per_shot", BULLETS_PER_SHOT)
	inst.set("bullet_damage_multiplier", BULLET_DAMAGE_MULTIPLIER)
	inst.set("bullet_spread", BULLET_SPREAD)
	_apply_weapon_base(inst)
	_set_valid_mags(inst)
	if "extra_description" in inst:
		inst.set("extra_description", "")
	var ip = inst.get_node_or_null("interaction_point")
	if ip != null:
		ip.set("title", WEAPON_NAME)
	var op = inst.get_node_or_null("offhand_point")
	if op is Node3D:
		(op as Node3D).position = OFFHAND_POS
	var ep = inst.get_node_or_null("ejection_point")
	if ep is Node3D:
		(ep as Node3D).position = EJECTION_POS
		(ep as Node3D).rotation = EJECTION_ROT
	var ps := PackedScene.new()
	var err: int = ps.pack(inst)
	inst.free()
	if err != OK:
		push_error(LOG_PREFIX + "failed to pack KS-23 weapon scene err=%d" % err)
		return false
	d[WEAPON_ID] = ps
	_log("registered new weapon item: %s (%s, mag=%d, ammo types=%s)" % [WEAPON_ID, WEAPON_NAME, MAX_BULLETS, str(AMMO_TYPES.keys())])
	return true


func _register_magazines(d: Dictionary) -> int:
	var base = load(BASE_MAG_SCENE)
	if base == null:
		push_error(LOG_PREFIX + "base magazine scene missing: " + BASE_MAG_SCENE)
		return 0
	var n := 0
	for sid in AMMO_TYPES:
		var def: Dictionary = AMMO_TYPES[sid]
		var inst = base.instantiate()
		if inst == null:
			continue
		inst.set("id", String(sid))
		inst.set("inventory_name", String(def["name"]))
		inst.set("description", String(def["desc"]))
		inst.set("max_bullets", int(def["rounds"]))
		inst.set("bullets_left", int(def["rounds"]))
		if "extra_description" in inst:
			inst.set("extra_description", "")
		var mip = inst.get_node_or_null("interaction_point")
		if mip != null:
			mip.set("title", String(def["name"]))
		var ps := PackedScene.new()
		var err: int = ps.pack(inst)
		inst.free()
		if err != OK:
			push_error(LOG_PREFIX + "failed to pack magazine scene %s err=%d" % [String(sid), err])
			continue
		d[String(sid)] = ps
		n += 1
		_log("registered new magazine item: %s (%s, %d rounds per box)" % [String(sid), String(def["name"]), int(def["rounds"])])
	return n


# ====================================================================================================
# 场景实例补丁：节点入树时按 id 识别
# ====================================================================================================
func _on_node_added(node: Node) -> void:
	if node == null or not _mod_active:
		return
	if node is RigidBody3D:
		_try_patch_root.call_deferred(node)
	var sc = node.get_script()
	if sc != null:
		var sp := String((sc as Script).resource_path)
		if sp.ends_with("bullet_spawner.gd"):
			_bind_bullet_spawner(node)
		elif sp.ends_with("admin_menu.gd"):
			_hook_admin_menu.call_deferred(node)


func _scan(n: Node) -> void:
	if n == null:
		return
	if n is RigidBody3D:
		_try_patch_root.call_deferred(n)
	var sc = n.get_script()
	if sc != null:
		var sp := String((sc as Script).resource_path)
		if sp.ends_with("bullet_spawner.gd"):
			_bind_bullet_spawner(n)
		elif sp.ends_with("admin_menu.gd"):
			_hook_admin_menu.call_deferred(n)
	for c in n.get_children():
		_scan(c)


## 给子弹生成器挂上 child_entered_tree：新生成的子弹（含对象池复用的）在入树后立刻换成 ks23_bullet.gd
func _bind_bullet_spawner(sp: Node) -> void:
	if sp == null or _bullet_spawner == sp or not _mod_active:
		return
	_bullet_spawner = sp
	if not sp.child_entered_tree.is_connected(_on_bullet_spawner_child):
		sp.child_entered_tree.connect(_on_bullet_spawner_child)
	_log("bullet spawner hooked: " + str(sp.get_path()))


func _on_bullet_spawner_child(node: Node) -> void:
	if node == null or _bullet_script == null or not _mod_active:
		return
	if not (node is Bullet):
		return
	if node.get_script() == _bullet_script:
		return
	node.set_script(_bullet_script)
	# 切换脚本后 @onready 引用已被重置：手动重新初始化（原版 bullet.gd 的 _ready 只有 space_state 赋值）
	if node.has_method("_ready"):
		node.call("_ready")


func _try_patch_root(root: Node) -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree() or not _mod_active:
		return
	if root.has_meta("sp_ks23_patched"):
		return
	var id = root.get("id")
	if id == null:
		return
	var sid := String(id)
	if sid == WEAPON_ID:
		_patch_weapon_root(root)
	elif AMMO_TYPES.has(sid):
		_patch_mag_root(root)


func _apply_weapon_data(root: Node) -> void:
	# 双保险：对象列表注册失败时，实例上仍强制写入模组数值
	root.set("inventory_name", WEAPON_NAME)
	root.set("description", WEAPON_DESC)
	root.set("max_bullets", MAX_BULLETS)
	root.set("bullets_per_shot", BULLETS_PER_SHOT)
	root.set("bullet_damage_multiplier", BULLET_DAMAGE_MULTIPLIER)
	root.set("bullet_spread", BULLET_SPREAD)
	_apply_weapon_base(root)
	_set_valid_mags(root)
	var ip = root.get_node_or_null("interaction_point")
	if ip != null:
		ip.set("title", WEAPON_NAME)
	var op = root.get_node_or_null("offhand_point")
	if op is Node3D:
		(op as Node3D).position = OFFHAND_POS
	var ep = root.get_node_or_null("ejection_point")
	if ep is Node3D:
		(ep as Node3D).position = EJECTION_POS
		(ep as Node3D).rotation = EJECTION_ROT


func _patch_weapon_root(root: Node) -> void:
	if _ks23_scene == null:
		_stats["fail"] += 1
		return
	root.set_meta("sp_ks23_patched", true)
	_apply_weapon_data(root)
	# 隐藏从 izh 场景继承的可见网格（保留原骨架与 anim_slide 动画轨道，无害）
	var old_mesh := _find_first_mesh(root)
	if old_mesh != null:
		old_mesh.mesh = null
		old_mesh.visible = false
	# 挂载 KS-23 模型（保留其 Skeleton3D 蒙皮）
	var wrapper := Node3D.new()
	wrapper.name = "SpKs23Model"
	wrapper.transform = Transform3D(MODEL_BASIS.scaled(Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)), MODEL_OFFSET)
	var model: Node = _ks23_scene.instantiate()
	if model == null:
		wrapper.free()
		_stats["fail"] += 1
		return
	wrapper.add_child(model)
	root.add_child(wrapper)
	# 泵动骨骼：计算把模型空间 -X 行程换算到 pump_02 局部坐标的位移向量
	var skel := _find_skeleton(model)
	var pump_idx := -1
	var delta := Vector3.ZERO
	if skel != null:
		pump_idx = skel.find_bone(PUMP_BONE)
		if pump_idx >= 0:
			var parent_idx: int = skel.get_bone_parent(pump_idx)
			var pbasis: Basis = Basis.IDENTITY
			if parent_idx >= 0:
				pbasis = skel.get_bone_global_rest(parent_idx).basis
			# skeleton 相对模型根（wrapper）的变换
			var skel_in_model: Transform3D = wrapper.global_transform.affine_inverse() * skel.global_transform
			var skel_delta: Vector3 = skel_in_model.basis.inverse() * Vector3(-PUMP_STROKE, 0.0, 0.0)
			delta = pbasis.inverse() * skel_delta
	var at = root.get_node_or_null("anim_slide_manager")
	var bpath := "parameters/blend_position"
	if root.get("slide_anim_parameter_path") != null:
		var sp := String(root.get("slide_anim_parameter_path"))
		if sp != "":
			bpath = sp
	var rest_pos := Vector3.ZERO
	if skel != null and pump_idx >= 0:
		rest_pos = skel.get_bone_rest(pump_idx).origin
	_guns[root.get_instance_id()] = {
		"root": root, "skel": skel, "bone": pump_idx, "rest": rest_pos,
		"delta": delta, "at": at, "path": bpath, "last": -999.0,
	}
	_stats["weapon"] += 1
	_log("patched KS-23 weapon: %s (pump_bone=%d, delta=%s)" % [String(root.name), pump_idx, str(delta)])


func _patch_mag_root(root: Node) -> void:
	var sid := String(root.get("id"))
	var def: Dictionary = AMMO_TYPES.get(sid, AMMO_TYPES[MAG_ID])
	var nm := String(def["name"])
	var rounds := int(def["rounds"])
	root.set_meta("sp_ks23_patched", true)
	root.set("inventory_name", nm)
	root.set("description", String(def["desc"]))
	root.set("max_bullets", rounds)
	var mip = root.get_node_or_null("interaction_point")
	if mip != null:
		mip.set("title", nm)
	var label_mat: StandardMaterial3D = _label_mats.get(String(def["label"]), null)
	var shell_mesh: Mesh = _shell_meshes.get(String(def["shell"]), null)
	var slots: Array = def["slots"]
	var full_mi: MeshInstance3D = root.get_node_or_null("AmmoIzh2")
	var empty_mi: MeshInstance3D = root.get_node_or_null("AmmoIzh3")
	var ok_full := false
	var ok_empty := false
	# 满盒：只保留纸盒 surface，并贴该弹种标签；盒内按发数摆放对应颜色的 23mm 弹壳
	if full_mi != null and _box_mesh != null:
		for i in full_mi.get_surface_override_material_count():
			full_mi.set_surface_override_material(i, null)
		full_mi.mesh = _box_mesh
		if label_mat != null:
			full_mi.set_surface_override_material(0, label_mat)
		full_mi.visible = true
		ok_full = true
		# 清掉可能存在的旧弹壳（重复补丁时）
		for c in full_mi.get_children():
			if String(c.name).begins_with("SpKs23Shell"):
				c.queue_free()
		if shell_mesh != null:
			var rbasis := Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
			for i in slots.size():
				var slot: Vector2 = slots[i]
				var shell := MeshInstance3D.new()
				shell.name = "SpKs23Shell%02d" % (i + 1)
				shell.mesh = shell_mesh
				shell.transform = Transform3D(rbasis.scaled(Vector3(SHELL_SCALE, SHELL_SCALE, SHELL_SCALE)), Vector3(slot.x, SHELL_BOTTOM_Y, slot.y))
				full_mi.add_child(shell)
	if empty_mi != null:
		for i in empty_mi.get_surface_override_material_count():
			empty_mi.set_surface_override_material(i, null)
		if label_mat != null:
			empty_mi.set_surface_override_material(0, label_mat)
		ok_empty = true
	_mags[root.get_instance_id()] = {"root": root}
	_stats["mag"] += 1
	_log("patched ammo box: %s -> %s (rounds=%d, shells=%d, full=%s, empty=%s)" % [String(root.name), sid, rounds, slots.size(), str(ok_full), str(ok_empty)])


func _find_first_mesh(root: Node) -> MeshInstance3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if String(mi.name) == "weapon_izh81" or (mi.mesh != null and String(mi.mesh.resource_name).contains("weapon_izh")):
				return mi
		for c in n.get_children():
			stack.append(c)
	return null


func _find_skeleton(n: Node) -> Skeleton3D:
	if n == null:
		return null
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


# ====================================================================================================
# 闪光弹致盲驱动（受害者本机）
# ====================================================================================================
## 主机下发：给受害者的 human.flash 增加致盲量 strength（原版 RPC_register_flash 同样是把强度加到 flash 上），
## 之后交给原版 human.gd 的 vitality_tick_timer 每 0.4s -0.06 自然衰减、HUD flash_gradient 渲染白屏与耳鸣。
func RPC_sp_ks23_flash_victim(remote_id: int, human_path: String, strength: float) -> void:
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net != null and not bool(_net.call("is_member_host", remote_id)):
		return
	var h = get_node_or_null(human_path)
	if h == null or not is_instance_valid(h) or not (h is Node):
		return
	var cur = h.get("flash")
	var c := float(cur) if cur != null else 0.0
	h.set("flash", clampf(c + maxf(strength, 0.0), 0.0, 1.0))


# ====================================================================================================
# 购买界面适配：警方 400P（人质模式） / 团队死斗 / 人质练习 / 竞技场
# ====================================================================================================
func _cur_gm():
	if _gm != null and is_instance_valid(_gm):
		return _gm
	if _globals == null or not is_instance_valid(_globals):
		_globals = get_node_or_null("/root/Globals")
		if _globals == null:
			return null
	var gm = _globals.get("gamemode")
	if gm != null and is_instance_valid(gm):
		return gm
	return null


func _gm_kind() -> String:
	if _gm == null or not is_instance_valid(_gm) or _gm.get_script() == null:
		return ""
	return String((_gm.get_script() as Script).resource_path).get_file().get_basename()


func _listing_slot(slot: int):
	var gm = _cur_gm()
	if gm == null:
		return null
	var l = gm.get("kit_listing_" + str(slot + 1))
	if l == null or not is_instance_valid(l):
		return null
	return l


func _listing_color(l) -> Color:
	if l == null or not is_instance_valid(l):
		return Color.WHITE
	var banner = l.get("desc_banner")
	if banner != null and is_instance_valid(banner):
		return (banner as ColorRect).color
	return Color.WHITE


func _primary_id(lo) -> String:
	if lo is Dictionary and (lo as Dictionary).has(0) and lo[0] is Array and (lo[0] as Array).size() > 0:
		return String((lo[0] as Array)[0])
	return ""


func _preset_index(idx: int) -> int:
	return clampi(idx, 0, KS23_PRESETS.size() - 1)


func _preset_mags(preset: int) -> Array:
	var out: Array = []
	for m in (KS23_PRESETS[_preset_index(preset)]["mags"] as Array):
		out.append(String(m))
	return out


func _preset_kit_name(preset: int) -> String:
	return "%s · %s" % [KS23_KIT_NAME, String(KS23_PRESETS[_preset_index(preset)]["name"])]


func _preset_kit_desc(preset: int) -> String:
	var lines: Array = KS23_PRESETS[_preset_index(preset)]["lines"]
	return "%s %s：%s。" % [KS23_KIT_DESC, String(KS23_PRESETS[_preset_index(preset)]["name"]), " + ".join(PackedStringArray(lines))]


## 以警方现有套装为底：主武器换成 KS-23、主武器弹药换成该槽位当前配置的弹药盒（普通/低致命/闪光）；副武器/其弹药/道具不变
func _build_police_ks23_loadout(lo: Dictionary, preset: int = 0) -> Dictionary:
	var out := {}
	var secondary := ""
	if lo.has(0) and lo[0] is Array and (lo[0] as Array).size() > 1:
		secondary = String((lo[0] as Array)[1])
	out[0] = [WEAPON_ID, secondary]
	out[1] = _preset_mags(preset)
	var s2: Array = []
	if lo.has(2) and lo[2] is Array:
		s2 = (lo[2] as Array).duplicate()
	out[2] = s2
	var s3: Array = []
	if lo.has(3) and lo[3] is Array:
		s3 = (lo[3] as Array).duplicate()
	out[3] = s3
	return out


func _local_team() -> int:
	var gm = _cur_gm()
	if gm == null:
		return -1
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
		if _net == null:
			return -1
	var sid = _net.get("steam_id")
	var t = gm.call("get_player_stat", int(sid), "team")
	return int(t) if t != null else -1


func _local_team_index() -> int:
	var t := _local_team()
	if t < 1:
		return -1
	return clampi(t - 1, 0, 1)


func _ensure_net() -> bool:
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null:
		return false
	return bool(_net.get("is_host"))


func _apply_ks23_listing(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var l = _listing_slot(slot)
	if l == null:
		return
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)


## 商店卡片统一缩放（保持卡片中心）并同步 original_position，供卡片的 hover 上浮逻辑与各模组 UI 定位使用
func _apply_card_layout(l) -> void:
	if l == null or not is_instance_valid(l) or not (l is Control):
		return
	var c := l as Control
	if not c.is_inside_tree():
		return
	var base = l.get_meta("sp_ks23_orig") if l.has_meta("sp_ks23_orig") else null
	if base == null:
		var o = l.get("original_position")
		if o != null and o is Vector2 and (o as Vector2) != Vector2.ZERO:
			base = o
		elif c.position != Vector2.ZERO:
			base = c.position
		else:
			return
		l.set_meta("sp_ks23_orig", base)
	var dx: float = CARD_BASE_W * (1.0 - CARD_SCALE) * 0.5
	var want := Vector2((base as Vector2).x + dx, (base as Vector2).y)
	if not c.scale.is_equal_approx(Vector2(CARD_SCALE, CARD_SCALE)):
		c.scale = Vector2(CARD_SCALE, CARD_SCALE)
	var orig = l.get("original_position")
	if orig == null or not (orig is Vector2) or not (orig as Vector2).is_equal_approx(want):
		l.set("original_position", want)
		c.position.x = want.x


func _poll_buy_menu() -> void:
	var gm = _cur_gm()
	if gm == null:
		if _gm != null:
			_gm = null
			_seen.clear()
			_pending.clear()
			_preset_slot.clear()
			_reset_preset_ui()
		return
	if gm != _gm:
		_gm = gm
		_seen.clear()
		_pending.clear()
		_preset_slot.clear()
		_reset_preset_ui()
	for s in 4:
		_apply_card_layout(_listing_slot(s))
	var kind := _gm_kind()
	if kind == "gamemode_arena":
		_poll_arena(gm)
	elif kind == "gamemode_tdm" or kind == "gamemode_practice":
		_poll_free(gm)
	else:
		_poll_hostage_400(gm)


func _poll_hostage_400(gm) -> void:
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	var slot := KS23_400_SLOT
	var pair = (los as Dictionary).get(slot)
	if not (pair is Array) or (pair as Array).size() < 2:
		return
	var pol = (pair as Array)[1]
	if not (pol is Dictionary):
		return
	if _seen.has(slot) and is_same(_seen[slot], pol):
		return
	var l = _listing_slot(slot)
	if l == null:
		return
	var cost_v = l.get("cost")
	if cost_v == null or int(cost_v) != KS23_400_COST:
		return
	if not _ensure_net():
		return
	_seen[slot] = pol
	var pid := _primary_id(pol)
	if pid == "" or pid == WEAPON_ID:
		return
	if randf() >= KS23_400_CHANCE:
		print(LOG_PREFIX + "400P kit refresh: police stays " + pid)
		return
	var pidx: int = _preset_index(int(_preset_slot.get(slot, 0)))
	var kname := _preset_kit_name(pidx)
	var kdesc := _preset_kit_desc(pidx)
	var ks_lo := _build_police_ks23_loadout(pol, pidx)
	(pair as Array)[1] = ks_lo
	(los as Dictionary)[slot] = pair
	_seen[slot] = ks_lo
	var col := _listing_color(l)
	print(LOG_PREFIX + "400P kit refresh: police rolled KS-23 (was " + pid + ", preset " + str(pidx + 1) + ")")
	_net.call("send", -1, self, "RPC_sp_ks23_state", [slot, ks_lo, kname, kdesc, col, 1])
	if _local_team_index() == 1:
		_apply_ks23_listing(slot, ks_lo, kname, kdesc, col)


## 若 SpPsg1 的竞技场掷骰已经接入 KS-23（合并版扩展包），由它统一掷骰后回调，本模组不再自行处理竞技场
func _arena_handled_by_psg() -> bool:
	var psg := get_node_or_null("/root/SpPsg1")
	return psg != null and psg.has_method("sp_arena_ks23_enabled")


func _free_chance() -> float:
	# 若同时装有 SpPkm（它先处理警方侧），剩余机会对半分，保证 KS-23 与 PKM 各约 1/3
	if get_node_or_null("/root/SpPkm") != null:
		return 0.5
	return KS23_FREE_CHANCE


func _arena_chance() -> float:
	if _arena_handled_by_psg():
		return 0.0
	if get_node_or_null("/root/SpPkm") != null or get_node_or_null("/root/SpPsg1") != null:
		return 0.5
	return KS23_ARENA_CHANCE


func _poll_free(gm) -> void:
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	if not _ensure_net():
		return
	var frame := Engine.get_process_frames()
	for s in 4:
		var pair = (los as Dictionary).get(s)
		if not (pair is Array) or (pair as Array).size() < 2:
			continue
		var pol = (pair as Array)[1]
		if not (pol is Dictionary):
			continue
		if _seen.has(s) and is_same(_seen[s], pol):
			continue
		# 新刷新的警方 loadout：先登记，并挂起几帧，让其它同时适配警方侧的模组（SpPkm）先处理
		_seen[s] = pol
		_pending.erase(s)
		var pid := _primary_id(pol)
		if pid == "" or pid == WEAPON_ID or pid == "pkm" or pid == "svds_1p78":
			continue
		var l = _listing_slot(s)
		if l == null:
			continue
		var cost_v = l.get("cost")
		if cost_v == null or int(cost_v) != 0:
			continue
		_pending[s] = {"pair": pair, "lo": pol, "due": frame + KS23_FREE_DELAY, "mode": "free"}
	_process_pending(gm, los, frame)


func _poll_arena(gm) -> void:
	if _arena_chance() <= 0.0:
		_pending.clear()
		return
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	if not _ensure_net():
		return
	var frame := Engine.get_process_frames()
	for s in 4:
		var pair = (los as Dictionary).get(s)
		if not (pair is Array) or (pair as Array).size() < 2:
			continue
		var lo = (pair as Array)[0]
		if not (lo is Dictionary):
			continue
		if _seen.has(s) and is_same(_seen[s], lo):
			continue
		_seen[s] = lo
		_pending.erase(s)
		var pid := _primary_id(lo)
		if pid == "" or pid == WEAPON_ID or pid == "pkm" or pid == "psg1" or pid == "svds_1p78":
			continue
		var l = _listing_slot(s)
		if l == null:
			continue
		var cost_v = l.get("cost")
		if cost_v == null or int(cost_v) != 0:
			continue
		_pending[s] = {"pair": pair, "lo": lo, "due": frame + KS23_ARENA_DELAY, "mode": "arena"}
	_process_pending(gm, los, frame)


## 同一次刷新里其它槽位是否已经出现指定模组武器（免费卡每回合 4 张全部换新，用当前 loadouts 判断即可）
func _other_slot_primary(los, slot: int, side: int, id: String) -> bool:
	for i in 4:
		if i == slot:
			continue
		var pr = (los as Dictionary).get(i)
		if not (pr is Array) or (pr as Array).size() <= side:
			continue
		var lo = (pr as Array)[side]
		if lo is Dictionary and (lo as Dictionary).has(0) and (lo as Dictionary)[0] is Array and ((lo as Dictionary)[0] as Array).size() > 0:
			if String(((lo as Dictionary)[0] as Array)[0]) == id:
				return true
	return false


func _process_pending(gm, los, frame: int) -> void:
	if _pending.is_empty():
		return
	var done: Array = []
	for s in _pending:
		var pd: Dictionary = _pending[s]
		if frame < int(pd["due"]):
			continue
		done.append(s)
		var orig = pd["lo"]
		var pair2 = (los as Dictionary).get(s)
		if not (pair2 is Array) or (pair2 as Array).size() < 2:
			continue
		var mode := String(pd["mode"])
		if mode == "free":
			# 已被其它模组（SpPkm）改写或已重新刷新 → 放弃
			if not is_same((pair2 as Array)[1], orig):
				continue
			# v1.7.0：同一次刷新里 KS-23 最多占 1 张卡（避免多张 KS-23 挤掉原版卡）
			if _other_slot_primary(los, s, 1, WEAPON_ID):
				continue
			if randf() >= _free_chance():
				continue
			var pidx: int = _preset_index(int(_preset_slot.get(s, 0)))
			var kname := _preset_kit_name(pidx)
			var kdesc := _preset_kit_desc(pidx)
			var ks_lo := _build_police_ks23_loadout(orig, pidx)
			(pair2 as Array)[1] = ks_lo
			(los as Dictionary)[s] = pair2
			_seen[s] = ks_lo
			var col := _listing_color(_listing_slot(s))
			if _net != null:
				_net.call("send", -1, self, "RPC_sp_ks23_state", [s, ks_lo, kname, kdesc, col, 1])
			if _local_team_index() == 1:
				_apply_ks23_listing(s, ks_lo, kname, kdesc, col)
		elif mode == "arena":
			# 已被 SpPsg1 / SpPkm 改写或已重新刷新 → 放弃
			if not is_same((pair2 as Array)[0], orig) or not is_same((pair2 as Array)[1], orig):
				continue
			# v1.7.0：同一次刷新里 KS-23 最多占 1 张卡
			if _other_slot_primary(los, s, 0, WEAPON_ID):
				continue
			if randf() >= _arena_chance():
				continue
			var pidx2: int = _preset_index(int(_preset_slot.get(s, 0)))
			var kname2 := _preset_kit_name(pidx2)
			var kdesc2 := _preset_kit_desc(pidx2)
			var ks_lo2 := _build_police_ks23_loadout(orig, pidx2)
			(pair2 as Array)[0] = ks_lo2
			(pair2 as Array)[1] = ks_lo2
			(los as Dictionary)[s] = pair2
			_seen[s] = ks_lo2
			var col2 := _listing_color(_listing_slot(s))
			if _net != null:
				_net.call("send", -1, self, "RPC_sp_ks23_state", [s, ks_lo2, kname2, kdesc2, col2, 0])
			if _local_team_index() == 0:
				_apply_ks23_listing(s, ks_lo2, kname2, kdesc2, col2)
	for s in done:
		_pending.erase(s)


## 供合并版 SpPsg1 竞技场掷骰命中 KS-23 时回调：base_lo 为原始卡 loadout，pair 为 [匪方, 警方] 数组
func sp_arena_apply_slot(gm, slot: int, pair, base_lo: Dictionary) -> void:
	var pidx: int = _preset_index(int(_preset_slot.get(slot, 0)))
	var kname := _preset_kit_name(pidx)
	var kdesc := _preset_kit_desc(pidx)
	var ks_lo := _build_police_ks23_loadout(base_lo, pidx)
	if pair is Array and (pair as Array).size() >= 2:
		(pair as Array)[0] = ks_lo
		(pair as Array)[1] = ks_lo
	var los = gm.get("loadouts")
	if los != null and los is Dictionary:
		(los as Dictionary)[slot] = pair
	_seen[slot] = ks_lo
	_pending.erase(slot)
	var col := _listing_color(_listing_slot(slot))
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net != null:
		_net.call("send", -1, self, "RPC_sp_ks23_state", [slot, ks_lo, kname, kdesc, col, 0])
	if _local_team_index() == 0:
		_apply_ks23_listing(slot, ks_lo, kname, kdesc, col)


func RPC_sp_ks23_state(remote_id: int, slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color, side: int) -> void:
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net == null:
		return
	if not bool(net.call("is_member_host", remote_id)):
		return
	if side >= 0 and _local_team_index() != side:
		return
	# 同步本端的 loadouts 副本（客户端收到广播后保持与主机一致；主机本地广播为幂等）
	if side >= 0 and side <= 1:
		var gm = _cur_gm()
		if gm != null:
			var los = gm.get("loadouts")
			if los != null and los is Dictionary and (los as Dictionary).has(slot):
				var pr = (los as Dictionary)[slot]
				if pr is Array and (pr as Array).size() >= 2:
					(pr as Array)[side] = loadout
					(los as Dictionary)[slot] = pr
		_seen[slot] = loadout
		_pending.erase(slot)
	_apply_ks23_listing(slot, loadout, kit_name, kit_desc, kit_color)


# ====================================================================================================
# 自由模式开发者菜单（admin_menu）：单独追加低致命弹 / 闪光弹弹药盒入口，便于测试
# （SpKs23 注册的弹药盒处于 "magazine" 组，原版 SpawnableListing.setup 会把它们从开发者菜单里隐藏）
# ====================================================================================================
func _hook_admin_menu(menu: Node) -> void:
	if menu == null or not is_instance_valid(menu) or not _mod_active:
		return
	if menu.has_meta("sp_ks23_items_added"):
		return
	# 等 admin_menu._ready 把原版物品按钮建完，再追加
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(menu) or not menu.is_inside_tree() or not _mod_active:
		return
	if menu.has_meta("sp_ks23_items_added"):
		return
	var box = menu.get_node_or_null(ADMIN_MENU_BOX_PATH)
	if box == null:
		return
	if _globals == null or not is_instance_valid(_globals):
		_globals = get_node_or_null("/root/Globals")
	if _globals == null:
		return
	var obj_list = _globals.get("object_list")
	if obj_list == null or not (obj_list is Dictionary):
		return
	menu.set_meta("sp_ks23_items_added", true)
	if not _admin_menus.has(menu):
		_admin_menus.append(menu)
	var listing_scene = load(SPAWNABLE_LISTING_SCENE)
	for id_v in ADMIN_EXTRA_ITEMS:
		var id := String(id_v)
		if not (obj_list as Dictionary).has(id) or not AMMO_TYPES.has(id):
			continue
		var dup := false
		for c in box.get_children():
			if c is Button and not c.is_queued_for_deletion():
				var kws = c.get("keywords")
				if kws != null and kws is Array and (kws as Array).has(id):
					dup = true
					break
		if dup:
			continue
		var def: Dictionary = AMMO_TYPES[id]
		var btn: Button = null
		if listing_scene != null:
			btn = listing_scene.instantiate()
			btn.focus_mode = Control.FOCUS_NONE
			box.add_child(btn)
			var kw: Array[String] = [id, String(def["name"]), "ammo", "ammo box", "ks23", "box", "magazine"]
			btn.set("keywords", kw)
			btn.text = String(def["name"])
			var icon = btn.get_node_or_null("bg/icon_texturerect")
			if icon is TextureRect:
				(icon as TextureRect).texture = _globals.call("get_item_inventory_icon", id)
			var bg = btn.get_node_or_null("bg_color")
			if bg is ColorRect:
				var c: Color = Color.ORANGE_RED
				c.a = 0.5
				(bg as ColorRect).color = c
		else:
			btn = Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.text = String(def["name"])
			box.add_child(btn)
		btn.pressed.connect(_on_admin_extra_pressed.bind(menu, id))
		_log("dev menu: added ammo box entry %s (%s)" % [id, String(def["name"])])


func _on_admin_extra_pressed(menu: Node, id: String) -> void:
	if not _mod_active:
		return
	if menu != null and is_instance_valid(menu) and menu.has_method("spawn_item"):
		menu.call("spawn_item", id)


# ====================================================================================================
# 警方侧弹种配置切换（购买卡片上的 ◀ ▶，交互仿照 SVD 原版 / 1P78 瞄具版切换；主机权威并广播）
# ====================================================================================================
func _team_allowed(team: int) -> bool:
	if team == 2:   # TEAM.POLICE
		return true
	var kind := _gm_kind()
	if kind == "gamemode_tdm" or kind == "gamemode_arena" or kind == "gamemode_practice":
		return team == 1
	return false


func _team_can_toggle_preset() -> bool:
	return _team_allowed(_local_team())


func _is_ks23_card(l) -> bool:
	if l == null or not is_instance_valid(l):
		return false
	var pcont = l.get("primary_item_container")
	if pcont != null and is_instance_valid(pcont):
		for c in pcont.get_children():
			if c is TextureRect and not c.is_queued_for_deletion() and (c as TextureRect).texture != null and is_instance_valid(c):
				if (c as TextureRect).texture.resource_path.contains("icon_ks23_"):
					return true
				break
	var pl = l.get("primary_item_label")
	if pl != null and is_instance_valid(pl):
		if (pl as Label).text.begins_with("KS-23"):
			return true
	return false


func _buy_panel() -> Node:
	if _gm == null or not is_instance_valid(_gm):
		return null
	if _preset_bm == null or not is_instance_valid(_preset_bm):
		_preset_bm = _gm.get_node_or_null("interface/buy_menu")
	if _preset_bm == null or not is_instance_valid(_preset_bm):
		return null
	if _preset_panel == null or not is_instance_valid(_preset_panel):
		_preset_panel = _preset_bm.get_node_or_null("kit_selection_panel")
	return _preset_panel


func _free_preset_ui_slot(slot: int) -> void:
	var ui = _preset_ui.get(slot, null)
	if ui != null and ui.get("layer") != null and is_instance_valid(ui["layer"]):
		var ly: Node = ui["layer"]
		# 先从场景树摘下再 queue_free：旧箭头立即停止接收鼠标事件，避免释放过程中触发 hover 回调
		if ly.get_parent() != null:
			ly.get_parent().remove_child(ly)
		ly.queue_free()
	_preset_ui.erase(slot)


func _reset_preset_ui() -> void:
	for slot in _preset_ui.keys():
		_free_preset_ui_slot(slot)
	_preset_ui.clear()
	_preset_bm = null
	_preset_panel = null


func _make_preset_arrow(dir: int, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.name = "PresetArrowLeft" if dir < 0 else "PresetArrowRight"
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.15, 0.15, 0.17, 0.92)
	sb_n.set_corner_radius_all(4)
	sb_n.set_border_width_all(1)
	sb_n.border_color = Color(1, 1, 1, 0.18)
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.32, 0.24, 0.42, 0.96)
	sb_h.border_color = Color(1, 1, 1, 0.55)
	var sb_p := sb_n.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(0.22, 0.16, 0.30, 0.96)
	var sb_d := sb_n.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color(0.10, 0.10, 0.11, 0.55)
	sb_d.border_color = Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var glyph := PresetArrowGlyph.new()
	glyph.dir = dir
	glyph.position = Vector2.ZERO
	glyph.size = sz
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(glyph)
	# 直接连到 glyph 的方法（不使用捕获 glyph 的 lambda）：glyph 释放时信号连接自动断开，
	# 不会出现 Godot 4.8 "Lambda capture at index 0 was freed" 崩溃
	b.mouse_entered.connect(glyph.set_hover.bind(true))
	b.mouse_exited.connect(glyph.set_hover.bind(false))
	return b


func _build_preset_ui(slot: int, l, panel: Node):
	var x := 0.0
	var y := 0.0
	var orig = l.get("original_position")
	if orig != null and orig is Vector2:
		x = (orig as Vector2).x
		y = (orig as Vector2).y
	if x == 0.0 and y == 0.0 and l is Control:
		x = (l as Control).position.x
		y = (l as Control).position.y
	var col := _listing_color(l)
	var card_scale: float = 1.0
	if l is Control:
		card_scale = (l as Control).scale.x
	var card_w: float = PRESET_CARD_W * card_scale
	var arrow_sz := Vector2(34.0, 28.0)

	var layer := Control.new()
	layer.name = "SpKs23PresetUI%d" % slot
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.position = Vector2.ZERO
	layer.size = (panel as Control).size
	panel.add_child(layer)

	# 卡片上方的配置切换条：◀  配置N  N/5  ▶
	var bar := ColorRect.new()
	bar.name = "PresetBar"
	bar.color = Color(0.04, 0.04, 0.045, 0.86)
	bar.position = Vector2(x, y - PRESET_BAR_GAP)
	bar.size = Vector2(card_w, PRESET_ARROW_BAR_H)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	var arrow_l := _make_preset_arrow(-1, Vector2(4.0, 5.0), arrow_sz)
	var arrow_r := _make_preset_arrow(1, Vector2(card_w - 38.0, 5.0), arrow_sz)
	bar.add_child(arrow_l)
	bar.add_child(arrow_r)
	arrow_l.pressed.connect(_on_preset_arrow.bind(slot, -1))
	arrow_r.pressed.connect(_on_preset_arrow.bind(slot, 1))
	var lbl := Label.new()
	lbl.name = "PresetLabel"
	lbl.position = Vector2(40.0, 4.0)
	lbl.size = Vector2(card_w - 80.0, 30.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 15)
	bar.add_child(lbl)

	# 卡片下方的配置说明面板
	var ap := ColorRect.new()
	ap.name = "PresetPanel"
	ap.color = Color(0.04, 0.04, 0.045, 0.78)
	ap.position = Vector2(x, y + CARD_BASE_H * card_scale + PRESET_PANEL_GAP)
	ap.size = Vector2(card_w, PRESET_PANEL_H)
	ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ap)
	var accent := ColorRect.new()
	accent.color = col
	accent.position = Vector2.ZERO
	accent.size = Vector2(card_w, 4.0)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(accent)
	var title := Label.new()
	title.position = Vector2(10.0, 8.0)
	title.size = Vector2(card_w - 20.0, 24.0)
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = col.lightened(0.35)
	title.text = "弹种配置"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(title)
	var sep := ColorRect.new()
	sep.color = Color(1.0, 1.0, 1.0, 0.14)
	sep.position = Vector2(10.0, 34.0)
	sep.size = Vector2(card_w - 20.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(sep)
	var body := Label.new()
	body.position = Vector2(10.0, 40.0)
	body.size = Vector2(card_w - 20.0, PRESET_PANEL_H - 46.0)
	body.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_theme_font_size_override("font_size", 13)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(body)

	return {"layer": layer, "bar": bar, "arrow_l": arrow_l, "arrow_r": arrow_r, "label": lbl, "panel": ap, "title": title, "body": body, "accent": accent, "key": "", "pos": Vector2(x, y), "scale": card_scale}


func _update_preset_ui(slot: int, l, ui: Dictionary) -> void:
	var enabled := false
	var e = l.get("enabled")
	if e != null:
		enabled = bool(e)
	var idx: int = _preset_index(int(_preset_slot.get(slot, 0)))
	# 卡片位置变化（例如界面布局变化）时重新对齐
	var orig = l.get("original_position")
	if orig != null and orig is Vector2:
		var op: Vector2 = orig
		if op != Vector2.ZERO and op != (ui["pos"] as Vector2):
			var d: Vector2 = op - (ui["pos"] as Vector2)
			(ui["bar"] as Control).position += d
			(ui["panel"] as Control).position = Vector2(op.x, op.y + CARD_BASE_H * float(ui.get("scale", 1.0)) + PRESET_PANEL_GAP)
			ui["pos"] = op
	var key := "%s|%d|%s" % [str(enabled), idx, str(ui["pos"])]
	if String(ui.get("key", "")) == key:
		return
	ui["key"] = key
	for b in [ui["arrow_l"], ui["arrow_r"]]:
		if b != null and is_instance_valid(b):
			(b as Button).disabled = not enabled
			(b as Button).modulate.a = 1.0 if enabled else 0.45
	var pr: Dictionary = KS23_PRESETS[idx]
	(ui["label"] as Label).text = "%s  %d/%d" % [String(pr["name"]), idx + 1, KS23_PRESETS.size()]
	(ui["label"] as Label).modulate = Color(1.0, 0.86, 0.45, 1.0)
	var lines: Array = pr["lines"]
	var txt := ""
	for ln in lines:
		txt += "· " + String(ln) + "\n"
	txt += "\n◀ ▶ 切换弹种配置"
	(ui["body"] as Label).text = txt


func _poll_preset_ui() -> void:
	var gm = _cur_gm()
	if gm == null:
		if not _preset_ui.is_empty():
			_reset_preset_ui()
		return
	var panel := _buy_panel()
	if panel == null:
		return
	var visible_now: bool = (panel as Control).is_visible_in_tree()
	var allowed := _team_can_toggle_preset()
	var seen_slots := {}
	for s in 4:
		var l = _listing_slot(s)
		if l == null:
			continue
		if not _is_ks23_card(l):
			_free_preset_ui_slot(s)
			continue
		seen_slots[s] = true
		if not visible_now:
			continue
		var cs := 1.0
		if l is Control:
			cs = (l as Control).scale.x
		var ui = _preset_ui.get(s, null)
		if ui != null and absf(float(ui.get("scale", 1.0)) - cs) > 0.001:
			_free_preset_ui_slot(s)
			ui = null
		if ui != null:
			var ly = ui.get("layer")
			if ly == null or not is_instance_valid(ly) or (ly as Node).get_parent() != panel:
				_free_preset_ui_slot(s)
				ui = null
		if ui == null:
			ui = _build_preset_ui(s, l, panel)
			if ui == null:
				continue
			_preset_ui[s] = ui
		(ui["layer"] as Control).visible = allowed
		if allowed:
			_update_preset_ui(s, l, ui)
	for s in _preset_ui.keys():
		if not seen_slots.has(s):
			_free_preset_ui_slot(s)


func _on_preset_arrow(slot: int, dir: int) -> void:
	if not _team_can_toggle_preset():
		return
	var l = _listing_slot(slot)
	if l == null or not _is_ks23_card(l):
		return
	var e = l.get("enabled")
	if e == null or not bool(e):
		return
	var cur: int = _preset_index(int(_preset_slot.get(slot, 0)))
	var nxt: int = (cur + dir + KS23_PRESETS.size()) % KS23_PRESETS.size()
	var net := get_node_or_null("/root/Network")
	if net == null:
		return
	# 统一走主机：主机改 loadout 并同步所有端
	net.call("send", 1, self, "RPC_sp_ks23_set_preset", [slot, nxt])


func RPC_sp_ks23_set_preset(remote_id: int, slot: int, preset: int) -> void:
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null or not bool(_net.get("is_host")):
		return
	var gm = _cur_gm()
	if gm == null:
		return
	var team_v = gm.call("get_player_stat", remote_id, "team")
	if team_v == null:
		return
	var team := int(team_v)
	if not _team_allowed(team):
		return
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	var pair = (los as Dictionary).get(slot)
	if not (pair is Array) or (pair as Array).size() < 2:
		return
	var idx_team := clampi(team - 1, 0, 1)
	var lo = (pair as Array)[idx_team]
	if not (lo is Dictionary):
		return
	if _primary_id(lo) != WEAPON_ID:
		return
	var pidx := _preset_index(preset)
	_preset_slot[slot] = pidx
	(lo as Dictionary)[1] = _preset_mags(pidx)
	if _gm_kind() == "gamemode_arena":
		(pair as Array)[0] = lo
		(pair as Array)[1] = lo
	(los as Dictionary)[slot] = pair
	_seen[slot] = lo
	_pending.erase(slot)
	var kname := _preset_kit_name(pidx)
	var kdesc := _preset_kit_desc(pidx)
	var col := _listing_color(_listing_slot(slot))
	print(LOG_PREFIX + "preset switch: slot %d -> %s (%s, by %d)" % [slot, String(KS23_PRESETS[pidx]["name"]), str((lo as Dictionary)[1]), remote_id])
	if _local_team() == team:
		_apply_ks23_listing(slot, lo, kname, kdesc, col)
	_net.call("send", -1, self, "RPC_sp_ks23_preset_state", [slot, team, pidx, lo, kname, kdesc, col])


func RPC_sp_ks23_preset_state(remote_id: int, slot: int, team: int, preset: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net == null:
		return
	if remote_id != int(net.get("steam_id")) and not bool(net.call("is_member_host", remote_id)):
		return
	_preset_slot[slot] = _preset_index(preset)
	if _local_team() != team:
		return
	# 同步本端的 loadouts 副本，保持与主机一致
	var gm = _cur_gm()
	if gm != null:
		var los = gm.get("loadouts")
		if los != null and los is Dictionary and (los as Dictionary).has(slot):
			var pair = (los as Dictionary)[slot]
			if pair is Array and (pair as Array).size() >= 2:
				var ti := clampi(team - 1, 0, 1)
				(pair as Array)[ti] = loadout
				if _gm_kind() == "gamemode_arena":
					(pair as Array)[0] = loadout
					(pair as Array)[1] = loadout
				(los as Dictionary)[slot] = pair
	_apply_ks23_listing(slot, loadout, kit_name, kit_desc, kit_color)


class PresetArrowGlyph extends Control:
	var dir: int = 1
	var col: Color = Color(1, 1, 1, 0.95)
	func set_hover(on: bool) -> void:
		col = Color(1.0, 0.93, 0.6, 1.0) if on else Color(1.0, 1.0, 1.0, 0.95)
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.5
		var hw := w * 0.20
		var hh := h * 0.30
		var pts: PackedVector2Array
		if dir < 0:
			pts = PackedVector2Array([Vector2(cx + hw, cy - hh), Vector2(cx + hw, cy + hh), Vector2(cx - hw, cy)])
		else:
			pts = PackedVector2Array([Vector2(cx - hw, cy - hh), Vector2(cx - hw, cy + hh), Vector2(cx + hw, cy)])
		draw_colored_polygon(pts, col)


# ====================================================================================================
# 每帧：泵动动画驱动 + 购买界面适配轮询
# ====================================================================================================
func _process(_delta: float) -> void:
	if not _mod_active:
		return
	if not _guns.is_empty():
		var dead: Array = []
		for key in _guns:
			var g: Dictionary = _guns[key]
			var root = g["root"]
			var skel = g["skel"]
			if not is_instance_valid(root) or skel == null or not is_instance_valid(skel) or int(g["bone"]) < 0:
				dead.append(key)
				continue
			var at = g["at"]
			var b := 0.0
			if at != null and is_instance_valid(at):
				var v = at.get(g["path"])
				if v != null:
					b = clampf(float(v), 0.0, 1.0)
			if absf(b - float(g["last"])) > 0.0005:
				g["last"] = b
				var pos: Vector3 = (g["rest"] as Vector3) + (g["delta"] as Vector3) * b
				(skel as Skeleton3D).set_bone_pose_position(int(g["bone"]), pos)
		for key in dead:
			_guns.erase(key)
	_poll_buy_menu()
	_poll_preset_ui()


# ====================================================================================================
# SPMod v0.6.5+ 可选模组联动（api = 1）
#   · 没有 /root/Globals/SPMod：独立运行，直接启用（与旧版行为一致）。
#   · 存在 SPMod：注册 mod_id="gun_ext"（版本号读 res://mods/sp_gun_ext/version.txt，独立包兜底读 sp_ks23/version.txt），
#     默认休眠，等 SPMod 通过回调下发 true/false 再 _activate() / _deactivate()。
# ====================================================================================================
const SP_OPTIONAL_ID := "gun_ext"
const SP_OPTIONAL_API := 1
var _spmod: Node = null
var _spmod_active: bool = false
var _spmod_initialized: bool = false
var _mod_active: bool = false

func _spmod_setup() -> void:
	_spmod = get_node_or_null("/root/Globals/SPMod")
	if _spmod == null or not _spmod.has_method("spmod_register_optional_mod"):
		# 没有 SPMod，或 SPMod 版本过旧（< v0.6.5，尚无 spmod_register_optional_mod 接口）：保持原本的独立运行行为，直接启用
		_set_mod_active(true)
		return
	var ok: bool = _spmod.call("spmod_register_optional_mod", SP_OPTIONAL_ID, _read_own_version(), SP_OPTIONAL_API, Callable(self, "_on_spmod_active"))
	if not ok:
		_set_mod_active(false)

func _on_spmod_active(active: bool) -> void:
	_set_mod_active(active)

func _set_mod_active(active: bool) -> void:
	if active == _spmod_active and _spmod_initialized:
		return
	_spmod_active = active
	_spmod_initialized = true
	if active:
		_activate()
	else:
		_deactivate()

func _read_own_version() -> String:
	for p in ["res://mods/sp_gun_ext/version.txt", "res://mods/sp_ks23/version.txt"]:
		if FileAccess.file_exists(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.READ)
			if f != null:
				var line: String = f.get_line().strip_edges()
				f.close()
				if line != "":
					return line
	return "0.2.0"
