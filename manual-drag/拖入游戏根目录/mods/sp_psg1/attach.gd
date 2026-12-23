extends Node
## SpPsg1 — HK PSG-1 精确射手步枪模组（独立新武器，原版 / SPMod / 与 SpPkm 共存）
##
## 机制：纯运行时注册 + 场景补丁，通过 project.binary 的标准 autoload 挂载，不依赖 SPMod。
##   1. 以游戏内 SVD（weapon_svds.tscn / weapon_standard.gd）为蓝本，克隆出全新的独立物品
##      "psg1"（武器）与 "magazine_psg1"（弹匣），注册进 Globals.object_list；原版 SVD（svds）完全不动。
##      - 数据套用 svd_1p78 并按用户要求强化：子弹 / 弹速 / 伤害 / 射速 / 换弹等沿用 SVD；枪重 8.0 kg（mass），
##        持握物理质量 3.0 kg（重武器通用上限，避免握持抖动），后坐力 ×0.20（11.0 → 2.2），散布 ×0.5，
##        握持强度/阻尼保持原版 50/20；extra_description 留空（持枪 HUD 底部不显示配件文字）
##   2. 新物品的网格换成用户提供的低模 HK PSG-1（psg1_gun.glb 枪身含自带瞄准镜 + psg1_bolt.glb 枪机/拉机柄
##      + psg1_mag.glb 弹匣），按部件骨骼拆分并对齐 SVD 的枪口/枪膛/弹匣挂点；原版 SVD 蒙皮网格隐藏。
##      - 枪机 + 拉机柄：随 anim_slide_manager 的 parameters/blend_position（0→1→0）沿枪管向后平移
##   3. 瞄准镜：PSG-1 自带瞄准镜的目镜处自建镜内视野 rig（SubViewport + 子相机 + 画面 quad + 分划板 + 暗镜片），
##      固定约 3.5× 倍率（相对 40° 开镜视角，子相机 fov 5.3°），zoom_point 移到目镜后方；不提供可变倍率；
##      分划板为 Mil-Dot（黑线 + 密位点，见 psg1_reticle.png）
##   4. 购买界面：800P 档（人质模式最高档）匪方侧纯随机刷新 —— 主机每次刷新时按 1/3 概率把匪方侧换成
##      HK PSG-1 套装（职业名「冷枪手」），并广播给匪方客户端；不提供手动切换，警方侧与其他档位不变
##      （v0.2.2：适配游戏 1.0.7 —— 1.0.7 的套牌改动只在警方 800 档新增 RPK，匪方 800 档奖池未变，本脚本逻辑照常）

const GUN_GLB := "res://mods/sp_psg1/psg1_gun.glb"
const BOLT_GLB := "res://mods/sp_psg1/psg1_bolt.glb"
const MAG_GLB := "res://mods/sp_psg1/psg1_mag.glb"
const RETICLE_PATH := "res://mods/sp_psg1/psg1_reticle.png"
const WEAPON_SCRIPT := "res://mods/sp_psg1/psg1_weapon.gd"

const PSG1_ID := "psg1"
const MAG_ID := "magazine_psg1"
const BASE_WEAPON_SCENE := "res://objects/items/weapons/weapon_svds.tscn"
const BASE_MAG_SCENE := "res://objects/items/magazines/magazine_svds.tscn"

const PSG1_NAME := "HK PSG-1"
const PSG1_DESC := "德国 HK 公司研制的半自动精确射手步枪，空枪重 8.0 kg，配有固定 3.5 倍光学瞄准镜。"
const MAG_NAME := "PSG-1 弹药"
const MAG_DESC := "HK PSG-1 的 10 发弹匣。"

## 数据：基础套用 svd_1p78，并按用户要求强化：
##   - 枪重 8.0 kg：mass（物品重量 / 离手物理质量）设为 8.0（物品栏显示 8.0kg、子弹击退等按 original_mass 计算）
##   - 持握物理质量 carry_mass 沿用游戏重武器（SVD 4.5kg / RPD 6kg / RG 6.2kg 均为 3.0）的上限 3.0：
##     item.gd 在持握时执行 `if carry_mass > 0 and carry_mass < mass: mass = carry_mass`，
##     若把持握质量也拉到 7~8kg，手部关节（pin joint）+ 每帧转向对齐会出现持续高频抖动
##   - 后坐力 ×0.20（SVD 原值 11.0 → 2.2；svd_1p78 为 ×0.30=3.3），配合 3.0 的持握质量后坐冲量更小
##   - 握持强度 / 阻尼保持原版 SVD 的 50 / 20：Physics.align_rotation 每物理帧直接写 angular_velocity = 角度误差 × power，
##     60Hz 下 power×dt 超过 1 会过冲（75×1.2=90 → 1.5 倍过冲，产生持续抖动），50×1.2=60 正好临界稳定
##   - 散布 ×0.5（SVD 原值 0.0 → 0.0，静止射击无散布）
const RECOIL_SCALE := 0.20
const SPREAD_SCALE := 0.5
const PSG1_MASS := 8.0
const PSG1_CARRY_MASS := 3.0
const GRIP_STRENGTH := 42.0
const GRIP_DAMPING := 20.0
const GRIP_ROT_DAMPING := 14.0
const MOD_VERSION := "0.1.1"

## 枪机 / 拉机柄后拉行程（武器根节点局部系 -Y 方向，米；对应 anim_slide_manager 的 blend_position 0→1）
const BOLT_TRAVEL := 0.09

## SVD 原始网格坐标系 → 武器根节点局部坐标系：v_root = (-x, z, y)（raw +Z 枪口、+Y 上、+X 左）
const RAW_TO_ROOT := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO)

## 瞄准镜内视野 rig（武器根节点局部系：+Y 枪口方向、+Z 上、+X 右）
const LENS_POS := Vector3(0.0, -0.02781, 0.17085)  # PSG-1 目镜镜片中心
const QUAD_W := 0.0388            # 镜内画面 quad 宽（米；PSG-1 目镜开口 0.0438×0.0408，缩进一点避免盖到镜圈）
const QUAD_H := 0.0408            # 镜内画面 quad 高（米）
const QUAD_SINK := 0.0015         # 画面 quad 放在目镜镜片前（靠射手一侧）1.5 mm
const EYE_BACK := 0.120           # zoom_point 在目镜后方的距离（米，眼距）
const SCOPE_CAM_FOV := 5.3        # 子视口相机 fov：固定约 3.5×（相对 40° 开镜视角，与 svd_1p78 一致）
const SCOPE_ZOOM_FOV := 40.0
const SCOPE_VIEW_FORWARD := 0.42  # 子视口相机位于镜片前方（越过物镜 0.401 m）
const SIGHT_ABOVE_BORE := 0.09685 # 镜轴（z=0.17085）高于枪膛轴线（z=0.074）的距离
const ZERO_DIST := 100.0          # 归零距离（米）
const RETICLE_FRAC := 0.86        # 分划板（Mil-Dot）尺寸占子视口比例；中心为瞄准点
const RETICLE_TIP_U := 0.5
const RETICLE_TIP_V := 0.5
const SCOPE_VP_SIZE := Vector2i(304, 320)  # 子视口分辨率（宽高比与 quad 一致，约 1.5× 猎枪 256 的清晰度）
const SCOPE_EYE_POS := Vector3(0.0, -0.14781, 0.17085)  # LENS_POS + (0,-EYE_BACK,0)

## 拉栓握持点：PSG-1 拉机柄在枪身左侧（根节点 -X），取行程中段；后拉到底点为 RACK_POS + (0,-BOLT_TRAVEL,0)
const RACK_POS := Vector3(-0.045, 0.60, 0.108)
const RACK_ROT := Vector3(0.0, 1.5708, -0.223)
## 持枪姿势（参考原版 SVD 的持枪视角；PSG-1 自带瞄准镜更高更粗，把枪整体压低、前移并略向左偏，避免走路/奔跑时挡住视野）
const HOLD_OFFSET := Vector3(0.025, -0.19, 0.27)
const HOLD_ROT := Vector3(0.04, 0.12, 0.0)
## 左手托枪点：PSG-1 弹匣井/扳机护圈前方下缘（根节点局部系；离左肩约 0.45m，左臂可自然握住，不会悬空）
const OFFHAND_POS := Vector3(-0.028, 0.21, 0.020)
const OFFHAND_ROT := Vector3(0.185, 0.268, -0.056)

## 800P 档位（kit_listing4，cost=800）：匪方侧随机刷新时加入 HK PSG-1 套装（职业名「冷枪手」）
## 原版 800 档匪方奖池为 special_commander(bubenka) / special_sniper(svds)，各 1/2；加入后三套各约 1/3
const PSG1_800_COST := 800
const PSG1_800_CHANCE := 1.0 / 3.0
## v1.5.0：匪方 800 档不再出现 SVD —— 奖池固定为 RPD(bubenka) / HK PSG-1 各 1/2
const PSG1_800_ROLL_CHANCE := 0.5
## v0.2.1：与 SpPkm 共存时 PKM 改为警匪双方刷新 —— 匪方 800 奖池 = HK PSG-1 / PKM / RPD(bubenka) 三选一，各约 1/3
const BANDIT_800_STEP := 1.0 / 3.0
const RPD_ID := "bubenka"
const RPD_MAG_ID := "magazine_bubenka"
const RPD_KIT_MAGS := 2
const PSG1_KIT_NAME := "冷枪手"
const PSG1_KIT_DESC := "配备 HK PSG-1 精确射手步枪的狙击套装。"
const PSG1_KIT_MAGS := 3

var _gun_mesh: ArrayMesh = null
var _bolt_mesh: ArrayMesh = null
var _mag_mesh: ArrayMesh = null
var _reticle_tex: Texture2D = null
var _tracked: Dictionary = {}   # weapon instance id -> {root, bolt, at, blend}
var _rigs: Array = []           # {weapon, sv, vp, cam, view_basis, lens_c, attr_src, shown}

# ---- 购买界面 800P 档随机刷新（匪方侧） ----
var _gm: Node = null
var _seen_bandit: Dictionary = {}  # slot -> 上次见过的匪方侧 loadout 字典（引用比较，用于识别刷新）
var _globals: Node = null          # 缓存 /root/Globals、/root/Network，避免每帧节点查找
var _net: Node = null


func _ready() -> void:
	_globals = get_node_or_null("/root/Globals")
	_net = get_node_or_null("/root/Network")
	var mats := _make_materials()
	_gun_mesh = _load_glb_mesh(GUN_GLB, mats, "psg1_gun")
	_bolt_mesh = _load_glb_mesh(BOLT_GLB, mats, "psg1_bolt")
	_mag_mesh = _load_glb_mesh(MAG_GLB, mats, "psg1_mag")
	if _gun_mesh == null:
		push_error("[SpPsg1] 无法加载 PSG-1 模型：" + GUN_GLB)
		return
	_load_reticle()
	set_process(false)   # 默认休眠：等 SPMod 回调 / 无 SPMod 时由 _activate() 打开
	_spmod_setup()


# SPMod 回调 true 时启用：注册 psg1 / magazine_psg1、开始扫描/挂接购买菜单
func _activate() -> void:
	if _mod_active:
		return
	_mod_active = true
	_register_items()
	print("[SpPsg1] v%s HK PSG-1 models loaded (gun surfaces=%d, bolt=%s, mag=%s, reticle=%s)" % [MOD_VERSION, 
		_gun_mesh.get_surface_count(), str(_bolt_mesh != null), str(_mag_mesh != null), str(_reticle_tex != null)])
	set_process(true)
	var tree := get_tree()
	if tree == null:
		return
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	_scan(tree.root)
	for i in 5:
		await tree.create_timer(0.5).timeout
		if not is_inside_tree() or not _mod_active:
			return
		_scan(tree.root)


# SPMod 回调 false 时休眠：撤销注册与购买菜单状态，恢复成「没有装」的状态
func _deactivate() -> void:
	if not _mod_active:
		return
	_mod_active = false
	set_process(false)
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	var g := _globals if (_globals != null and is_instance_valid(_globals)) else get_node_or_null("/root/Globals")
	if g != null:
		var ol = g.get("object_list")
		if ol != null and ol is Dictionary:
			(ol as Dictionary).erase(PSG1_ID)
			(ol as Dictionary).erase(MAG_ID)
	_reset_buy_menu_state()
	_gm = null
	_seen_bandit.clear()
	_tracked.clear()
	for rig in _rigs:
		var sv = rig.get("sv")
		if sv != null and is_instance_valid(sv):
			var holder = (sv as Node).get_parent()
			if holder != null and is_instance_valid(holder):
				holder.queue_free()
	_rigs.clear()
	print("[SpPsg1] deactivated (dormant)")


# ====================================================================================================
# 资源
# ====================================================================================================
func _make_materials() -> Dictionary:
	# 与游戏内 SVD 的覆盖材质一致，保证与游戏美术风格统一
	var metal := StandardMaterial3D.new()
	metal.resource_name = "psg1_metal"
	metal.albedo_color = Color(0.20, 0.195, 0.19, 1.0)
	metal.metallic = 0.90
	metal.metallic_specular = 0.5
	metal.roughness = 0.50
	var polymer := StandardMaterial3D.new()
	polymer.resource_name = "psg1_polymer"
	polymer.albedo_color = Color(0.075, 0.075, 0.08, 1.0)
	polymer.metallic = 0.0
	polymer.metallic_specular = 0.45
	polymer.roughness = 0.65
	var wood := StandardMaterial3D.new()
	wood.resource_name = "psg1_wood"
	wood.albedo_color = Color(0.2314, 0.1765, 0.1294, 1.0)
	wood.metallic = 0.0
	wood.metallic_specular = 0.4
	wood.roughness = 0.45
	var lens := StandardMaterial3D.new()
	lens.resource_name = "psg1_lens"
	lens.albedo_color = Color(0.13, 0.159, 0.21, 1.0)
	lens.metallic = 0.60
	lens.metallic_specular = 0.6
	lens.roughness = 0.12
	var brass := StandardMaterial3D.new()
	brass.resource_name = "psg1_brass"
	brass.albedo_color = Color(0.62, 0.33, 0.11, 1.0)
	brass.metallic = 0.90
	brass.metallic_specular = 0.5
	brass.roughness = 0.35
	return {"psg1_metal": metal, "psg1_polymer": polymer, "psg1_wood": wood, "psg1_lens": lens, "psg1_brass": brass}


func _mat_for(mats: Dictionary, mname: String) -> Material:
	var key := mname.get_slice(".", 0)   # 去掉 Blender 导出可能附加的 .001 后缀
	if mats.has(key):
		return mats[key]
	return mats["psg1_metal"]


func _load_glb_mesh(path: String, mats: Dictionary, mesh_name: String) -> ArrayMesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		push_error("[SpPsg1] append_from_file failed: %s err=%d" % [path, err])
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null:
		push_error("[SpPsg1] generate_scene failed: " + path)
		return null
	var src: Mesh = null
	var stack: Array = [scn]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			src = (n as MeshInstance3D).mesh
			break
		for c in n.get_children():
			stack.append(c)
	if src == null:
		push_error("[SpPsg1] no mesh in " + path)
		scn.free()
		return null
	var out := ArrayMesh.new()
	out.resource_name = mesh_name
	for s in src.get_surface_count():
		var sm: Material = src.surface_get_material(s)
		var mname: String = "psg1_metal"
		if sm != null and sm.resource_name != "":
			mname = sm.resource_name
		var st := SurfaceTool.new()
		st.create_from(src, s)
		var arr: Array = src.surface_get_arrays(s)
		if arr[Mesh.ARRAY_NORMAL] == null:
			st.generate_normals()
		st.set_material(_mat_for(mats, mname))
		st.commit(out)
	scn.free()
	if out.get_surface_count() == 0:
		return null
	return out


func _load_reticle() -> void:
	var img := Image.new()
	if img.load(RETICLE_PATH) == OK:
		_reticle_tex = ImageTexture.create_from_image(img)
	else:
		print("[SpPsg1] WARN: reticle texture missing: ", RETICLE_PATH)


# ====================================================================================================
# 注册独立新物品（psg1 / magazine_psg1）
# ====================================================================================================
func _register_items() -> void:
	var g := get_node_or_null("/root/Globals")
	if g == null:
		await get_tree().process_frame
		g = get_node_or_null("/root/Globals")
	if g == null:
		push_error("[SpPsg1] Globals autoload missing")
		return
	var obj_list = g.get("object_list")
	if obj_list == null or not (obj_list is Dictionary):
		push_error("[SpPsg1] Globals.object_list missing")
		return
	var d: Dictionary = obj_list
	if not d.has(PSG1_ID):
		_register_weapon(d)
	if not d.has(MAG_ID):
		_register_magazine(d)


func _register_weapon(d: Dictionary) -> void:
	var base = load(BASE_WEAPON_SCENE)
	if base == null:
		push_error("[SpPsg1] base weapon scene missing: " + BASE_WEAPON_SCENE)
		return
	var inst = base.instantiate()
	if inst == null:
		return
	# 换成 PSG-1 专用武器脚本（继承 weapon_standard.gd，只重写拉栓握持点）。
	# 注意：set_script 会把脚本变量全部重置为默认值，所以先快照场景里原有的脚本属性，换完脚本后原样恢复
	var wscript = load(WEAPON_SCRIPT)
	if wscript != null:
		var saved_props := {}
		for p in inst.get_property_list():
			if (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				saved_props[p.name] = inst.get(p.name)
		inst.set_script(wscript)
		for k in saved_props.keys():
			inst.set(k, saved_props[k])
	inst.set("id", PSG1_ID)
	inst.set("inventory_name", PSG1_NAME)
	inst.set("description", PSG1_DESC)
	if "extra_description" in inst:
		inst.set("extra_description", "")
	var ip = inst.get_node_or_null("interaction_point")
	if ip != null:
		ip.set("title", PSG1_NAME)   # 地上/桌面物品标签显示 HK PSG-1（原场景里写死为 SVD）
	inst.set("recoil", float(inst.get("recoil")) * RECOIL_SCALE)
	if inst.get("bullet_spread") != null:
		inst.set("bullet_spread", float(inst.get("bullet_spread")) * SPREAD_SCALE)
	# 枪重 8.0 kg（mass = 物品重量/离手质量）+ 持握物理质量 3.0（重武器通用上限，避免握持抖动）；握持强度/阻尼保持原版 50/20
	inst.set("mass", PSG1_MASS)
	inst.set("carry_mass", PSG1_CARRY_MASS)
	inst.set("grip_strength", GRIP_STRENGTH)
	inst.set("grip_damping", GRIP_DAMPING)
	inst.set("grip_rotational_damping", GRIP_ROT_DAMPING)
	var vm = inst.get("valid_magazine_ids")
	if vm is Array:
		(vm as Array).clear()
		(vm as Array).append(MAG_ID)
	# 持枪姿势：参考原版 SVD，压低/前移/略偏左以抵消 PSG-1 粗大瞄准镜的遮挡；开镜姿势沿用 SVD 的 holding_aim_offset
	inst.set("holding_offset", HOLD_OFFSET)
	inst.set("holding_rotation_offset", HOLD_ROT)
	# 左手托枪点（模板里一并改掉；运行时 _patch_gun_root 再兜底一次）
	var op = inst.get_node_or_null("offhand_point")
	if op is Node3D:
		(op as Node3D).position = OFFHAND_POS
		(op as Node3D).rotation = OFFHAND_ROT
	var sname := "default"
	if inst.get_script() != null:
		sname = String((inst.get_script() as Script).resource_path)
	var ps := PackedScene.new()
	var err: int = ps.pack(inst)
	inst.free()
	if err != OK:
		push_error("[SpPsg1] failed to pack PSG-1 weapon scene err=%d" % err)
		return
	d[PSG1_ID] = ps
	print("[SpPsg1] registered weapon item: %s (recoil=%.2f, mass=%.1fkg carry=%.1fkg, grip=%.0f/%.0f, spread x%.1f, mags=%s, script=%s)" % [PSG1_ID, 11.0 * RECOIL_SCALE, PSG1_MASS, PSG1_CARRY_MASS, GRIP_STRENGTH, GRIP_DAMPING, SPREAD_SCALE, MAG_ID, sname])


func _register_magazine(d: Dictionary) -> void:
	var base = load(BASE_MAG_SCENE)
	if base == null:
		push_error("[SpPsg1] base magazine scene missing: " + BASE_MAG_SCENE)
		return
	var inst = base.instantiate()
	if inst == null:
		return
	inst.set("id", MAG_ID)
	inst.set("inventory_name", MAG_NAME)
	inst.set("description", MAG_DESC)
	if "extra_description" in inst:
		inst.set("extra_description", "")
	var mip = inst.get_node_or_null("interaction_point")
	if mip != null:
		mip.set("title", MAG_NAME)
	var ps := PackedScene.new()
	var err: int = ps.pack(inst)
	inst.free()
	if err != OK:
		push_error("[SpPsg1] failed to pack PSG-1 magazine scene err=%d" % err)
		return
	d[MAG_ID] = ps
	print("[SpPsg1] registered magazine item: " + MAG_ID)


# ====================================================================================================
# 场景补丁：psg1 换成 PSG-1 网格 + 瞄准镜 rig；magazine_psg1 换成 PSG-1 弹匣
# ====================================================================================================
func _on_node_added(node: Node) -> void:
	if not _mod_active:
		return
	if node is RigidBody3D:
		_try_patch_root.call_deferred(node)


func _scan(n: Node) -> void:
	if n == null:
		return
	if n is RigidBody3D:
		_try_patch_root.call_deferred(n)
	for c in n.get_children():
		_scan(c)


func _try_patch_root(root: Node) -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree() or not _mod_active:
		return
	if root.has_meta("sp_psg1_patched"):
		return
	var id = root.get("id")
	if id == null:
		return
	var sid := String(id)
	if sid == PSG1_ID:
		_patch_gun_root(root)
	elif sid == MAG_ID:
		_patch_mag_root(root)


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


func _find_svd_mesh(root: Node) -> MeshInstance3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and String(mi.mesh.resource_name).to_lower().contains("weapon_svds"):
				return mi
		for c in n.get_children():
			stack.append(c)
	return null


func _patch_gun_root(root: Node) -> void:
	if _gun_mesh == null:
		return
	root.set_meta("sp_psg1_patched", true)
	# 隐藏原版 SVD 蒙皮网格（Skeleton3D / anim_slide / anim_slide_manager 全部保留，滑机动画照常驱动）
	var svd_mi := _find_svd_mesh(root)
	if svd_mi != null:
		svd_mi.visible = false
	# 枪身（含 PSG-1 自带瞄准镜）挂在武器根节点下，顶点在 SVD 原始网格坐标系
	var body := MeshInstance3D.new()
	body.name = "SpPsg1Body"
	body.mesh = _gun_mesh
	root.add_child(body)
	body.transform = RAW_TO_ROOT
	# 枪机 + 拉机柄：单独网格，随 blend_position 沿枪管向后平移
	var bolt: MeshInstance3D = null
	if _bolt_mesh != null:
		bolt = MeshInstance3D.new()
		bolt.name = "SpPsg1Bolt"
		bolt.mesh = _bolt_mesh
		root.add_child(bolt)
		bolt.transform = RAW_TO_ROOT
	# 拉栓握持点：原版 rack_point 每帧被同步回 SVD 右侧原位，不能改；新建 psg1_rack_point（PSG-1 左侧拉机柄行程中段）
	var prp = root.get_node_or_null("psg1_rack_point")
	if prp == null:
		prp = Marker3D.new()
		prp.name = "psg1_rack_point"
		root.add_child(prp)
	(prp as Node3D).position = RACK_POS
	(prp as Node3D).rotation = RACK_ROT
	var prp2 = root.get_node_or_null("psg1_rack_point_back")
	if prp2 == null:
		prp2 = Marker3D.new()
		prp2.name = "psg1_rack_point_back"
		root.add_child(prp2)
	(prp2 as Node3D).position = RACK_POS + Vector3(0.0, -BOLT_TRAVEL, 0.0)
	(prp2 as Node3D).rotation = RACK_ROT
	# 左手托枪点
	var op = root.get_node_or_null("offhand_point")
	if op is Node3D:
		(op as Node3D).position = OFFHAND_POS
		(op as Node3D).rotation = OFFHAND_ROT
	_attach_scope_view(root)
	var at := root.get_node_or_null("anim_slide_manager")
	_tracked[root.get_instance_id()] = {"root": root, "bolt": bolt, "at": at, "blend": -1.0}
	print("[SpPsg1] patched PSG-1 weapon (%s)" % str(root.name))


func _patch_mag_root(root: Node) -> void:
	if _mag_mesh == null:
		return
	var mi: MeshInstance3D = null
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			mi = n as MeshInstance3D
			break
		for c in n.get_children():
			stack.append(c)
	if mi == null:
		return
	root.set_meta("sp_psg1_patched", true)
	for i in mi.get_surface_override_material_count():
		mi.set_surface_override_material(i, null)
	mi.mesh = _mag_mesh
	mi.skin = null
	mi.skeleton = NodePath("")
	# 渲染结果 = 弹匣物品根节点局部系下的 RAW_TO_ROOT * 原始网格坐标（与枪身同一 raw 坐标系，挂到 magazine_point 即落进弹匣井）
	mi.transform = RAW_TO_ROOT
	mi.visible = true
	print("[SpPsg1] patched PSG-1 magazine (%s)" % str(root.name))


# ====================================================================================================
# 瞄准镜内视野（克隆原版猎枪 ScopeViewport rig，固定 3.5× 倍率）
# ====================================================================================================
func _attach_scope_view(weapon: Node) -> void:
	var lens_c: Vector3 = LENS_POS + Vector3(0.0, -QUAD_SINK, 0.0)
	# 归零俯角：把整个镜内画面绕镜轴右向 (+X) 下压 theta，使视线在 ZERO_DIST 处与枪膛轴线相交
	var theta: float = atan(SIGHT_ABOVE_BORE / ZERO_DIST)
	# 局部系：quad 在 XY 平面、法线 +Z；绕 X 转 90° 后法线朝射手(-Y)、局部 +Y 朝上(+Z)、局部 -Z 朝前(+Y)
	var view_basis := Basis(Vector3(1, 0, 0), deg_to_rad(90.0) - theta)
	var holder := Node3D.new()
	holder.name = "SpPsg1Scope"
	weapon.add_child(holder)

	# ---- 镜内画面 quad（1×1 QuadMesh 按目镜开口尺寸缩放）+ 子视口 + 子相机 + 分划板 ----
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var sv := MeshInstance3D.new()
	sv.name = "ScopeView"
	sv.mesh = qm
	sv.transform = Transform3D(view_basis * Basis.from_scale(Vector3(QUAD_W, QUAD_H, 1.0)), lens_c)
	sv.visible = false
	holder.add_child(sv)

	var vp := SubViewport.new()
	vp.name = "SubViewport"
	vp.size = SCOPE_VP_SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sv.add_child(vp)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = SCOPE_CAM_FOV
	cam.near = 0.05
	cam.far = 4000.0
	cam.current = true
	vp.add_child(cam)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.disable_ambient_light = true
	sv.material_override = mat

	if _reticle_tex != null:
		var ret := TextureRect.new()
		ret.name = "reticle"
		ret.texture = _reticle_tex
		ret.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ret.stretch_mode = TextureRect.STRETCH_SCALE
		ret.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.add_child(ret)
		var vp_size := Vector2(vp.size)
		var s: float = RETICLE_FRAC * vp_size.y
		ret.size = Vector2(s, s)
		ret.position = Vector2(vp_size.x * 0.5 - RETICLE_TIP_U * s, vp_size.y * 0.5 - RETICLE_TIP_V * s)

	# 暗色镜片背板（quad 不可见时显示为深色镜片；放在画面 quad 稍靠枪口一侧）
	var sb := MeshInstance3D.new()
	sb.name = "ScopeBack"
	sb.mesh = qm
	sb.transform = Transform3D(view_basis * Basis.from_scale(Vector3(QUAD_W, QUAD_H, 1.0)), lens_c + Vector3(0.0, 0.0006, 0.0))
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.1553, 0.1552, 0.16, 1.0)
	bmat.roughness = 0.15
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sb.material_override = bmat
	holder.add_child(sb)

	# 把开镜相机（zoom_point）移到目镜后方、镜轴上
	var zp: Node3D = weapon.get_node_or_null("zoom_point")
	if zp == null:
		zp = Marker3D.new()
		zp.name = "zoom_point"
		weapon.add_child(zp)
	zp.position = SCOPE_EYE_POS
	zp.rotation = Vector3.ZERO
	weapon.set("zoom_point", zp)
	weapon.set("zoom_fov", SCOPE_ZOOM_FOV)
	_rigs.append({"weapon": weapon, "sv": sv, "sb": sb, "vp": vp, "cam": cam, "view_basis": view_basis, "lens_c": lens_c, "attr_src": null, "shown": false})


func _process(_delta: float) -> void:
	if not _mod_active:
		return
	# 拉机柄 / 枪机：跟随 anim_slide_manager 的 blend_position（0=闭锁在前，1=后拉到底）
	if not _tracked.is_empty():
		var dead: Array = []
		for key in _tracked:
			var t: Dictionary = _tracked[key]
			var root = t.get("root")
			if not is_instance_valid(root):
				dead.append(key)
				continue
			var bolt = t.get("bolt")
			if not is_instance_valid(bolt):
				continue
			var at = t.get("at")
			var blend := 0.0
			if at != null and is_instance_valid(at):
				var v = at.get("parameters/blend_position")
				if v != null:
					blend = clampf(float(v), 0.0, 1.0)
			if absf(blend - float(t.get("blend", -1.0))) > 0.002:
				t["blend"] = blend
				(bolt as Node3D).transform = Transform3D(RAW_TO_ROOT.basis, RAW_TO_ROOT * Vector3(0.0, 0.0, -BOLT_TRAVEL * blend))
		for k in dead:
			_tracked.erase(k)
	# 镜内视野 rig：本机玩家持枪时才显示画面 quad 并刷新子视口；子相机跟随枪身，环境/曝光跟随玩家相机
	if not _rigs.is_empty():
		var dead_rigs: Array = []
		for rig in _rigs:
			var w = rig.weapon
			var sv = rig.sv
			var vp: SubViewport = rig.vp
			var cam: Camera3D = rig.cam
			if not is_instance_valid(w) or not is_instance_valid(sv) or vp == null or cam == null:
				dead_rigs.append(rig)
				continue
			var human = null
			var am = w.get("anchor_master")
			if am != null and am is Arm:
				human = (am as Arm).human
			var enabled: bool = human != null and bool(Network.is_authority(human))
			if enabled != bool(rig.get("shown", false)):
				rig["shown"] = enabled
				sv.visible = enabled
				vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
				var sb = rig.get("sb")
				if is_instance_valid(sb):
					(sb as Node3D).visible = not enabled   # avoid z-fighting between the dark lens backing and the live quad
			if not enabled:
				continue
			var vb: Basis = rig.view_basis
			var lc: Vector3 = rig.lens_c
			cam.global_transform = (w as Node3D).global_transform * Transform3D(vb, lc + vb * Vector3(0.0, 0.0, -SCOPE_VIEW_FORWARD))
			var pvp: Viewport = w.get_viewport()
			if pvp == null:
				continue
			var pc: Camera3D = pvp.get_camera_3d()
			if pc == null or pc == cam:
				continue
			if cam.environment != pc.environment:
				cam.environment = pc.environment
			var pa = pc.attributes
			if pa != null and pa is CameraAttributesPractical and rig.attr_src != pa:
				rig.attr_src = pa
				var a: CameraAttributesPractical = (pa as CameraAttributesPractical).duplicate()
				a.dof_blur_far_enabled = false
				a.dof_blur_near_enabled = true
				a.dof_blur_near_distance = 1.8
				a.dof_blur_near_transition = 0.7
				a.dof_blur_amount = 0.22
				cam.attributes = a
		for r in dead_rigs:
			_rigs.erase(r)
	_poll_buy_menu()


# ====================================================================================================
# 购买界面：800P 档（kit_listing4，cost=800）匪方侧「纯随机刷新」
#   - 原版 800 档匪方奖池为 special_commander(bubenka+tt) / special_sniper(svds+tt)，各 1/2；
#   - 主机在每次 800 档刷新（gamemode.loadouts[3][0] 被重新赋值）时对匪方侧掷骰：
#       v0.2.1 起（与 SpPkm 共存）：HK PSG-1（「冷枪手」）/ PKM（「机枪手」，回调 SpPkm.sp_bandit_apply_800）/ RPD(bubenka) 各约 1/3；
#       单独安装（无 SpPkm）：HK PSG-1 / RPD 各约 1/2；
#     仅匪方侧、仅 800 档生效；警方侧与其他档位完全不变；不提供任何手动切换。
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


func _listing_800():
	var gm = _cur_gm()
	if gm == null:
		return null
	return gm.get_node_or_null("interface/buy_menu/kit_selection_panel/kit_listing4")


func _poll_buy_menu() -> void:
	var gm = _cur_gm()
	if gm == null:
		_reset_buy_menu_state()
		return
	if gm != _gm:
		_gm = gm
		_seen_bandit.clear()
	var kind := _gm_kind()
	if kind == "gamemode_arena":
		_poll_host_roll_arena(gm)
	elif kind == "gamemode_tdm" or kind == "gamemode_practice":
		_poll_host_roll_free(gm)
	else:
		_poll_host_roll_800(gm)


func _reset_buy_menu_state() -> void:
	if _gm == null:
		return
	_gm = null
	_seen_bandit.clear()


func _listing_color(l) -> Color:
	if l == null or not is_instance_valid(l):
		return Color.WHITE
	var banner = l.get("desc_banner")
	if banner != null and is_instance_valid(banner):
		return (banner as ColorRect).color
	return Color.WHITE


## 以本次匪方 800 档套装为底：主武器换成 HK PSG-1、主武器弹药换成 PSG1_KIT_MAGS 个 PSG-1 弹匣；副武器/其弹药/道具不变
func _build_bandit_psg1_loadout(lo: Dictionary) -> Dictionary:
	var out := {}
	var secondary := ""
	if lo.has(0) and lo[0] is Array and (lo[0] as Array).size() > 1:
		secondary = String((lo[0] as Array)[1])
	out[0] = [PSG1_ID, secondary]
	var mags: Array = []
	for i in PSG1_KIT_MAGS:
		mags.append(MAG_ID)
	out[1] = mags
	var s2: Array = []
	if lo.has(2) and lo[2] is Array:
		s2 = (lo[2] as Array).duplicate()
	out[2] = s2
	var s3: Array = []
	if lo.has(3) and lo[3] is Array:
		s3 = (lo[3] as Array).duplicate()
	out[3] = s3
	return out


## 以本次匪方 800 档套装为底：主武器换成 RPD(bubenka)、主武器弹药换成 RPD_KIT_MAGS 个弹链盒；副武器/其弹药/道具不变
func _build_bandit_rpd_loadout(lo: Dictionary) -> Dictionary:
	var out := {}
	var secondary := ""
	if lo.has(0) and lo[0] is Array and (lo[0] as Array).size() > 1:
		secondary = String((lo[0] as Array)[1])
	out[0] = [RPD_ID, secondary]
	var mags: Array = []
	for i in RPD_KIT_MAGS:
		mags.append(RPD_MAG_ID)
	out[1] = mags
	var s2: Array = []
	if lo.has(2) and lo[2] is Array:
		s2 = (lo[2] as Array).duplicate()
	out[2] = s2
	var s3: Array = []
	if lo.has(3) and lo[3] is Array:
		s3 = (lo[3] as Array).duplicate()
	out[3] = s3
	return out


## RPD 卡片信息：沿用原版 commander 套装的名称/描述/颜色
func _rpd_card_meta(gm) -> Dictionary:
	var nm := "COMMANDER"
	var ds := ""
	var col := Color(0.92, 0.86, 0.38, 1.0)
	if gm != null:
		var kl = gm.get("kit_list")
		if kl is Dictionary and (kl as Dictionary).has("special_commander"):
			var k = (kl as Dictionary)["special_commander"]
			if k != null:
				var kn = k.get("name")
				var kd = k.get("desc")
				var kc = k.get("color")
				if kn != null:
					nm = String(kn)
				if kd != null:
					ds = String(kd)
				if kc != null and kc is Color:
					col = kc
	return {"name": nm, "desc": ds, "color": col}


func _poll_host_roll_800(gm) -> void:
	# 快速路径：800 档这段匪方 loadout 的引用没变就直接返回（绝大多数帧只做几次字典/数组取值，不查节点）
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	var pair = (los as Dictionary).get(3)
	if not (pair is Array) or (pair as Array).size() < 1:
		return
	var ban = (pair as Array)[0]
	if not (ban is Dictionary):
		return
	if _seen_bandit.has(3) and is_same(_seen_bandit[3], ban):
		return
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null or not bool(_net.get("is_host")):
		return
	var l4 = _listing_800()
	if l4 == null:
		return
	var cost_v = l4.get("cost")
	# 800 档卡在警方切成 1P78 瞄具版 SVD 时价格为 1000，仍视为 800 档
	if cost_v == null or (int(cost_v) != PSG1_800_COST and int(cost_v) != 1000):
		return
	_seen_bandit[3] = ban
	var b_id := ""
	if ban.has(0) and ban[0] is Array and (ban[0] as Array).size() > 0:
		b_id = String((ban[0] as Array)[0])
	if b_id == "" or b_id == PSG1_ID or b_id == "pkm":
		return
	# v1.5.0：匪方 800 奖池 = RPD(bubenka) / HK PSG-1 各 1/2（不再出现 SVD）
	# v0.2.1：PKM 改为警匪双方刷新 —— 与 SpPkm 共存时匪方奖池 = HK PSG-1 / PKM / RPD(bubenka) 三选一，各约 1/3
	var pkm_node = get_node_or_null("/root/SpPkm")
	var pkm_ok: bool = pkm_node != null and pkm_node.has_method("sp_bandit_apply_800")
	var want_psg := false
	var want_pkm := false
	if pkm_ok:
		var roll := randf()
		want_psg = roll < BANDIT_800_STEP
		want_pkm = (not want_psg) and roll < 2.0 * BANDIT_800_STEP
	else:
		want_psg = randf() < PSG1_800_ROLL_CHANCE
	var final_lo: Dictionary
	var kname: String
	var kdesc: String
	var col: Color
	var log_was := b_id
	if want_pkm:
		pkm_node.call("sp_bandit_apply_800", gm, 3, pair, ban)
		_seen_bandit[3] = (pair as Array)[0]
		print("[SpPsg1] 800 kit refresh: bandit rolled PKM (was %s)" % log_was)
		return
	if want_psg:
		final_lo = _build_bandit_psg1_loadout(ban)
		kname = PSG1_KIT_NAME
		kdesc = PSG1_KIT_DESC
		col = _listing_color(l4)
	else:
		if b_id == RPD_ID:
			# v0.2.1：上一回合匪方卡片若是 PKM（1000P），游戏换回 RPD 卡片时 cost 不会自己复位 —— 本端是匪方就恢复 800P
			if _local_team_index() == 0:
				_ensure_base_price(l4)
			print("[SpPsg1] 800 kit refresh: bandit stays RPD (bubenka)")
			return
		# 原版 special_sniper(svds) 等 → 换成 RPD(bubenka) 套装
		final_lo = _build_bandit_rpd_loadout(ban)
		var meta := _rpd_card_meta(gm)
		kname = String(meta.name)
		kdesc = String(meta.desc)
		col = meta.color
	(pair as Array)[0] = final_lo
	(los as Dictionary)[3] = pair
	_seen_bandit[3] = final_lo
	if want_psg:
		print("[SpPsg1] 800 kit refresh: bandit rolled HK PSG-1 (was %s)" % log_was)
	else:
		print("[SpPsg1] 800 kit refresh: bandit rolled RPD (was %s, svds removed from bandit 800 pool)" % log_was)
	_net.call("send", -1, self, "RPC_sp_psg1_800_state", [3, final_lo, kname, kdesc, col])
	if _local_team_index() == 0:
		_apply_psg1_card(3, final_lo, kname, kdesc, col)


# ====================================================================================================
# 免费刷新模式适配：团队死斗 / 人质练习（双阵营）/ 竞技场（全员匪方）
#   - 每回合开局 initialize_kits 随机生成 4 张 0 元卡并替换 loadouts[slot] 引用 → 这里检测到新引用就掷骰
#   - 匪方侧每张卡：约 1/3「冷枪手」（HK PSG-1）/ 约 1/3「机枪手」（PKM，v0.2.1 起）/ 约 1/3 原版卡
#   - 竞技场（全员匪方）：由这里统一四路掷骰 —— PSG-1 / PKM / KS-23 / 原版 各约 1/4
# ====================================================================================================
func _gm_kind() -> String:
	var gm = _cur_gm()
	if gm == null or gm.get_script() == null:
		return ""
	return String((gm.get_script() as Script).resource_path).get_file().get_basename()


func _listing_slot(slot: int):
	var gm = _cur_gm()
	if gm == null:
		return null
	var l = gm.get("kit_listing_" + str(slot + 1))
	if l == null or not is_instance_valid(l):
		return null
	return l


func _apply_psg1_listing(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var l = _listing_slot(slot)
	if l == null:
		return
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)


func _free_side_local(side: int) -> bool:
	return side < 0 or _local_team_index() == side


func RPC_sp_psg1_free_state(remote_id: int, slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color, side: int) -> void:
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
	if net == null:
		return
	if not bool(net.call("is_member_host", remote_id)):
		return
	if not _free_side_local(side):
		return
	_apply_psg1_listing(slot, loadout, kit_name, kit_desc, kit_color)


func _free_host_ready(gm):
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return null
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null or not bool(_net.get("is_host")):
		return null
	return los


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


# 团队死斗 / 人质练习：匪方侧每张卡约 1/3「冷枪手」/ 1/3「机枪手(PKM)」/ 1/3 保持原样
# （警方侧由 SpPkm 掷「机枪手」、SpKs23 掷「KS-23 霰弹枪手」；v0.2.1 起 PKM 警匪双方刷新）
func _poll_host_roll_free(gm) -> void:
	var los = _free_host_ready(gm)
	if los == null:
		return
	var pkm_node = get_node_or_null("/root/SpPkm")
	var pkm_ok: bool = pkm_node != null and pkm_node.has_method("sp_free_apply_slot")
	for s in 4:
		var pair = (los as Dictionary).get(s)
		if not (pair is Array) or (pair as Array).size() < 2:
			continue
		var ban = (pair as Array)[0]
		if not (ban is Dictionary):
			continue
		if _seen_bandit.has(s) and is_same(_seen_bandit[s], ban):
			continue
		_seen_bandit[s] = ban
		var b_id := ""
		if ban.has(0) and ban[0] is Array and (ban[0] as Array).size() > 0:
			b_id = String((ban[0] as Array)[0])
		if b_id == "" or b_id == PSG1_ID or b_id == "svds_1p78" or b_id == "pkm":
			continue
		# v1.7.0：同一次刷新里每种模组武器最多占 1 张卡（避免多张模组卡挤掉原版卡）
		var r := randf()
		if r < PSG1_800_CHANCE:
			if _other_slot_primary(los, s, 0, PSG1_ID):
				continue
			var psg_lo := _build_bandit_psg1_loadout(ban)
			(pair as Array)[0] = psg_lo
			(los as Dictionary)[s] = pair
			_seen_bandit[s] = psg_lo
			var col := _listing_color(_listing_slot(s))
			_net.call("send", -1, self, "RPC_sp_psg1_free_state", [s, psg_lo, PSG1_KIT_NAME, PSG1_KIT_DESC, col, 0])
			if _free_side_local(0):
				_apply_psg1_listing(s, psg_lo, PSG1_KIT_NAME, PSG1_KIT_DESC, col)
		elif r < 2.0 * PSG1_800_CHANCE and pkm_ok:
			if _other_slot_primary(los, s, 0, "pkm"):
				continue
			pkm_node.call("sp_free_apply_slot", gm, s, pair, 0, ban)
			_seen_bandit[s] = (pair as Array)[0]


# 竞技场（全员匪方、卡免费、4 张卡每回合随机）：每张卡 1/3「冷枪手」/ 1/3「机枪手(PKM)」/ 1/3 保持原样
func sp_arena_ks23_enabled() -> bool:
	# 合并版（含 KS-23 模组）：竞技场由本函数统一四路掷骰并回调 SpKs23.sp_arena_apply_slot
	return true


func _poll_host_roll_arena(gm) -> void:
	var los = _free_host_ready(gm)
	if los == null:
		return
	var pkm_node = get_node_or_null("/root/SpPkm")
	var ks23_node = get_node_or_null("/root/SpKs23")
	var has_ks23: bool = ks23_node != null and ks23_node.has_method("sp_arena_apply_slot")
	var step: float = 0.25 if has_ks23 else PSG1_800_CHANCE
	for s in 4:
		var pair = (los as Dictionary).get(s)
		if not (pair is Array) or (pair as Array).size() < 2:
			continue
		var lo = (pair as Array)[0]
		if not (lo is Dictionary):
			continue
		if _seen_bandit.has(s) and is_same(_seen_bandit[s], lo):
			continue
		_seen_bandit[s] = lo
		var p_id := ""
		if lo.has(0) and lo[0] is Array and (lo[0] as Array).size() > 0:
			p_id = String((lo[0] as Array)[0])
		if p_id == "" or p_id == PSG1_ID or p_id == "svds_1p78" or p_id == "ks23":
			continue
		# v1.7.0：同一次刷新里每种模组武器最多占 1 张卡（重复命中视为原版卡，保证每回合至少有原版卡可买）
		var r := randf()
		if r < step:
			if _other_slot_primary(los, s, 0, PSG1_ID):
				continue
			var psg_lo := _build_bandit_psg1_loadout(lo)
			(pair as Array)[0] = psg_lo
			(pair as Array)[1] = psg_lo
			(los as Dictionary)[s] = pair
			_seen_bandit[s] = psg_lo
			var col := _listing_color(_listing_slot(s))
			_net.call("send", -1, self, "RPC_sp_psg1_free_state", [s, psg_lo, PSG1_KIT_NAME, PSG1_KIT_DESC, col, 0])
			if _free_side_local(0):
				_apply_psg1_listing(s, psg_lo, PSG1_KIT_NAME, PSG1_KIT_DESC, col)
		elif r < 2.0 * step and pkm_node != null and pkm_node.has_method("sp_arena_apply_slot"):
			if _other_slot_primary(los, s, 0, "pkm"):
				continue
			pkm_node.call("sp_arena_apply_slot", gm, s, pair, lo)
			_seen_bandit[s] = (pair as Array)[0]
		elif has_ks23 and r < 3.0 * step:
			if _other_slot_primary(los, s, 0, "ks23"):
				continue
			ks23_node.call("sp_arena_apply_slot", gm, s, pair, lo)
			_seen_bandit[s] = (pair as Array)[0]


func _apply_psg1_card(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	if slot != 3:
		return
	var l = _listing_800()
	if l == null:
		return
	var cost_v = l.get("cost")
	if cost_v == null or (int(cost_v) != PSG1_800_COST and int(cost_v) != 1000):
		return
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)
	_ensure_base_price(l)


## 800 档非 PKM / 非 1P78 卡片售价复位为 800P（上一回合若是 PKM 或 1P78 版 SVD，卡片 cost 会残留 1000）
func _ensure_base_price(l) -> void:
	if l == null or not is_instance_valid(l):
		return
	var cost_v = l.get("cost")
	if cost_v != null and int(cost_v) == 1000:
		l.set("cost", PSG1_800_COST)
		var pl = l.get_node_or_null("bg/price_banner/price_label")
		if pl != null and pl is Label:
			(pl as Label).text = "%sP" % PSG1_800_COST


func RPC_sp_psg1_800_state(remote_id: int, slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var net := get_node_or_null("/root/Network")
	if net == null:
		return
	if not bool(net.call("is_member_host", remote_id)):
		return
	if _local_team_index() != 0:
		return
	_apply_psg1_card(slot, loadout, kit_name, kit_desc, kit_color)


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
