extends Node
## SpPkm — PKM 通用机枪模组（独立新武器，原版 Standard Procedures 与 SPMod 环境通用）
##
## 机制：纯运行时注册 + 场景补丁，通过 project.binary 的标准 autoload 挂载，不依赖 SPMod。
##   1. 以游戏内弹链机枪 RPD（weapon_bubenka.tscn / weapon_belt_fed.gd）为蓝本，克隆出全新的独立物品
##      "pkm"（武器）与 "magazine_pkm"（弹链盒），注册进 Globals.object_list；原版 RPD（bubenka）完全不动。
##      - 后坐力比 RPD 小；子弹 / 射速 / 枪口焰等沿用 RPD；extra_description 留空（持枪 HUD 底部不显示配件文字）
##      - 枪声：取自 Tarkov 的 PKM 实录音频（pkm_outdoor_close_oneshot_01..06），按原版 RPD 枪声（bubenka_shoot01.ogg，
##        RMS -8.2 dBFS）逐条对齐响度后转成 ogg 随模组附带；运行时克隆 RPD 的枪口焰效果场景、仅替换其
##        AudioStreamPlayer3D 的 stream（6 条随机不重复 + 与原版相同的 3D 衰减参数），注册为独立效果 "muzzle_flash_pkm"
##      - 持枪姿势按参考图重新调校（holding_offset / holding_rotation_offset / 瞄准参数 / 左手握持点）
##   2. 新物品的网格换成用户提供的低模 PKM（pkm.glb 枪身 + pkm_cover.glb 机匣盖 + pkm_mag.glb 弹链盒）
##   3. 机匣盖：pkm_cover.glb 单独挂在枪身网格下，随 anim_slide_manager 的 parameters/cover/blend_position
##      绕前端铰链翻开（与 RPD 的 is_cover_raised / RPC_toggle_cover / 换弹流程一致）
##   4. 购买界面（v0.2.1 起警匪双方刷新，v0.2.2 适配游戏 1.0.7）：
##      - 人质模式 800P 档（kit_listing4）：警方侧由本脚本掷骰，PKM 约 1/3，其余保留原版 800 档结果
##        （1.0.6：Groza / SVD 各约 1/2；1.0.7：COMMANDER 套装随机出 Groza 或 RPK，SVD 单独一套 —— 最终约
##        PKM 1/3、SVD 1/3、Groza 1/6、RPK 1/6）；SVD 可切 1P78 瞄具版；
##        匪方侧由 SpPsg1 统一掷骰，奖池为 HK PSG-1 / PKM / RPD 各约 1/3，命中 PKM 时回调本脚本 sp_bandit_apply_800；
##      - 团队死斗 / 人质练习免费卡：警方侧 PKM 约 1/3（其余与 KS-23 平分），匪方侧 PKM 约 1/3（其余与 PSG-1 平分）；
##      - 竞技场：由 SpPsg1 统一四路掷骰（PSG-1 / PKM / KS-23 / 原版 各约 1/4）；
##      - 卡片售价：800 档 PKM 卡片显示 1000P（cost=1000，原版 RPC_select_kit 按 cost 扣费）；免费卡保持免费
##   5. 数值（v0.2.2）：单发伤害 = 原 PKM 实际伤害 × 1.45（武器 bullet_damage_multiplier = 1.45，
##      由 ks23_bullet.gd 在子弹侧生效——原版 bullet.trigger() 不写回该倍率）；枪重 mass = 7.5 kg

const GUN_GLB := "res://mods/sp_pkm/pkm.glb"
const HANDLE_GLB := "res://mods/sp_pkm/pkm_handle.glb"        # 拉机柄 + 拉机杆（随枪机后坐/复进平移）
const BELT_GLB := "res://mods/sp_pkm/pkm_belt.glb"            # 蒙皮弹链（12 根骨骼链，做绳索物理 / 射击抖动）
const WEAPON_SCRIPT := "res://mods/sp_pkm/pkm_weapon.gd"      # PKM 专用武器脚本（继承 weapon_belt_fed.gd：精细拉栓动作）
const SND_DIR := "res://mods/sp_pkm/snd"
const BASE_MUZZLE_SCENE := "res://objects/effects/muzzle_flashes/muzzle_flash_bubenka.tscn"
const PKM_MUZZLE_EFFECT := "muzzle_flash_pkm"
const SHOOT_PITCH_RANDOM := 1.1
const COVER_GLB := "res://mods/sp_pkm/pkm_cover.glb"
const MAG_GLB := "res://mods/sp_pkm/pkm_mag.glb"

const PKM_ID := "pkm"
const MAG_ID := "magazine_pkm"
const BASE_ID := "bubenka"
const BASE_MAG_ID := "magazine_bubenka"
const BASE_WEAPON_SCENE := "res://objects/items/weapons/weapon_bubenka.tscn"
const BASE_MAG_SCENE := "res://objects/items/magazines/magazine_bubenka.tscn"

const PKM_NAME := "PKM"
const PKM_DESC := "发射 7.62×54mmR 弹药的弹链供弹通用机枪，全枪重 7.5 kg。"
const MAG_NAME := "PKM 弹药"
const MAG_DESC := "PKM 通用机枪的 100 发弹链盒。"

## 后坐力：RPD 原值 8.0，PKM 更小（用户要求「后坐力改小一点」）
const RECOIL_SCALE := 0.6

## 单发伤害（v0.2.2）：原版 bullet.trigger() 不写回 new_damage_multiplier（武器上的 bullet_damage_multiplier 实际不生效，
## 原版 RPD 的 1.2 也从未参与结算），所以 PKM 原先的实际单发伤害 = RPD 同款弹道（等效倍率 1.0）。
## 现在把武器倍率设为 1.45 并由 ks23_bullet.gd 落到 PKM 子弹上：实际单发伤害 = 原伤害 × 1.45。
const DAMAGE_SCALE := 1.45
## 枪重（v0.2.1 起）：物品重量 / 离手物理质量 7.5 kg；持握物理质量沿用原版 RPD 的 carry_mass（3.0 kg，重武器上限，避免握持抖动）
const PKM_MASS := 7.5

## 第一人称持枪姿势：不瞄准时（站立不动 / 走路 / 奔跑）统一采用原版 RPD 的 holding_offset (0.02,-0.27,0.2)，
## 即枪身压得较低、只露出枪管前段（用户要求：站立不动不瞄准时改成和奔跑一样的视角，和原版 RPD 一致）；
## 启动时还会从 bubenka 场景读取原值存到 _rpd_hold_offset，运行时每帧强制同步（见 _update_hold_pose）
## 瞄准姿态沿用 RPD 原值（holding_aim_offset=(0.07,0.015,0.23)，不做第一人称直接瞄准的改动）
const HOLD_OFFSET := Vector3(0.02, -0.27, 0.2)
const HOLD_ROT := Vector3(0.0, 0.0, 0.0)
const AIM_OFFSET := Vector3(0.07, 0.015, 0.23)
const AIM_ROT := Vector3(0.0, 0.0, 0.0)
## 左手握持点（武器根节点局部系：+X 枪身右侧、+Y 枪口、+Z 上；对应原始网格 raw (x,y,z) -> root (-x, z, y)）
## 左手（副手）在 arm_manager.offhand_process 里直接取 offhand_point（不镜像）的全局变换，所以这里写的是左手实际落点：
## 取前护木左侧下缘（原始网格 x=+0.03 为枪身左侧、护木 z 0.42~0.66 的中间、y≈0.03 贴近护木下沿），左手托握护木（与参考图一致）；
## RPD 原握点 (-0.052,0.169,0.024) 在 PKM 上会落进弹链盒内部，之前放在弹链盒外侧也不符合参考图
const OFFHAND_POS := Vector3(-0.03, 0.52, 0.03)
const OFFHAND_ROT := Vector3(-0.08, -0.336, -0.224)   # 沿用原版 RPD 的 offhand_point 旋转

## 拉机柄 / 枪机：pkm_handle.glb（拉机柄 charginghandle + 拉机杆 chargingrod）在原始网格坐标系里沿 raw -Z（向后）平移，
## 位移 = slide_blend * HANDLE_TRAVEL；slide 参数来自武器 anim_slide_manager 的 parameters/slide/blend_position
## （原版 chamber_round / 拉栓 tween 都会驱动它，所以拉栓与射击时都能看到拉机柄后坐-复进）
const HANDLE_TRAVEL := 0.09
## 拉栓握持点：放在 PKM 模型自己的拉机柄上（原始网格 charginghandle x[-0.066,-0.025] y[0.071,0.083] z[0.123,0.147]
## → 武器根局部系 x 右 0.025~0.066、y 前 0.123~0.147、z 上 0.071~0.083；RPD 原 rack_point (0.056,0.079,0.109) 在 PKM 上是空的）
const RACK_POS := Vector3(0.062, 0.135, 0.077)
const RACK_ROT := Vector3(0.125758, 3.099416, -0.068848)   # 沿用 RPD 的 rack_point 朝向（抓握横置拉机柄的姿势）
const RACK_TRAVEL := 0.09                                    # 后拉行程（与 HANDLE_TRAVEL 一致，手随拉机柄一起向后）

## 机匣盖：pkm_cover.glb 的顶点在 RPD 原始网格坐标系（+Z 枪口、+Y 上、+X 枪身左侧）里；
## 铰链位于机匣盖前端，开盖 = 绕原始 +X 轴正向旋转（后端抬起）
const HINGE := Vector3(0.0, 0.118, 0.262)
const COVER_OPEN_DEG := 70.0

## RPD 原始网格坐标系 → 武器根节点局部坐标系：v_root = (-x, z, y)
const RAW_TO_ROOT := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO)

## 弹链：弹链盒 pkm_mag.glb 只留盒体；弹链是蒙皮网格 pkm_belt.glb（12 根骨骼的链条），挂在弹链盒网格下的
## SpPkmBeltPivot（支点在弹链离开盒口处的 junction J = BELT_PIVOT，原始网格坐标系）里：
##   - 未上弹（弹链盒在手上 / 地上，没有挂到枪上）：骨骼链按绳索（verlet）物理自由垂落 —— 固定在盒顶出口（第 0 点）与
##     盒口 junction（第 8 点）两处，其余点受重力下垂、带盒体 AABB 碰撞，所以整条弹链（拱起的那段 + 垂下的尾段）都会软下来，
##     盒体转动 / 移动时自然甩动；
##   - 上弹后（挂到枪上）：骨骼全部回到模型原始姿态（固定），pivot 只做小幅弹簧摆动：
##     射击时 bullets_left 减少 → 进弹冲量；枪械晃动（移动加减速 / 转动角速度）→ 惯性滞后带动，微微抖动
const BELT_PIVOT := Vector3(0.16, -0.003, -0.02)
const BELT_SPRING_K := 780.0      # 上弹后回正弹簧：角频率 ~28 rad/s（约 4.4 Hz）
const BELT_SPRING_C := 16.0       # 阻尼比 ~0.29，单发后约 0.3 s 衰减
const BELT_KICK_X := 1.3          # 每发沿 raw X 轴的角速度冲量（rad/s；单发峰值约 1.2°，600 发/分连发时约 1.6°）
const BELT_KICK_Z := 0.45         # 每发绕 raw Z 轴的轻微扭动
const BELT_LAG_ACC := 0.35        # 上弹后：枪械线性加速度（m/s^2）→ 尾段角加速度（rad/s^2）
const BELT_LAG_ANG := 4.0         # 上弹后：枪械角速度（rad/s）→ 尾段角加速度（rad/s^2），让弹链滞后于枪身晃动
const BELT_LAG_MAX := 10.0        # 惯性带动项的限幅（rad/s^2），保证只是「微微」抖动
## 绳索物理（未上弹时）：骨骼链静止路径（原始网格坐标系，与 pkm_belt.glb 顶点同坐标系，由 bl_build_pkm_belt_rig.py 生成）
const BELT_BONE_COUNT := 12
const BELT_PIN_J := 8             # 第 8 个点固定在盒口 junction（弹链在此处从盒体右侧垂下）
const BELT_PATH := [
	Vector3(-0.083, 0.156, -0.02), Vector3(-0.072, 0.208, -0.02), Vector3(-0.0234, 0.221, -0.02),
	Vector3(0.0297, 0.2173, -0.02), Vector3(0.0631, 0.1769, -0.02), Vector3(0.1002, 0.138, -0.02),
	Vector3(0.1397, 0.1023, -0.02), Vector3(0.1514, 0.0502, -0.02), Vector3(0.16, -0.003, -0.02),
	Vector3(0.1615, -0.062, -0.02), Vector3(0.162, -0.121, -0.02), Vector3(0.1605, -0.18, -0.02),
	Vector3(0.162, -0.239, -0.02),
]
const BELT_BOX_MIN := Vector3(-0.202, -0.039, -0.071)   # 弹链盒盒体 AABB（原始网格坐标系，用于绳索碰撞）
const BELT_BOX_MAX := Vector3(0.149, 0.152, 0.03)
const BELT_BOX_PAD := 0.02        # 碰撞体外扩（约链节半厚 + 余量），防止链节/弹壳穿进盒体
const BELT_GRAVITY := 9.8
const BELT_ROPE_DAMP := 0.985     # 每物理步速度衰减
const BELT_ROPE_ITER := 4         # 距离约束迭代次数

## 800P 档位（人质模式 / 购买界面最高档，kit_listing4 cost=800）：
## 警方侧：主机在每次 800 档刷新时以 PKM_800_CHANCE 概率把警方侧换成 PKM 套装（原版两套概率随之各变为 1/3）；
## 匪方侧（v0.2.1）：由 SpPsg1 掷骰（HK PSG-1 / PKM / RPD 各约 1/3），命中 PKM 时回调 sp_bandit_apply_800；
## 卡片售价（v0.2.1）：PKM 卡片 1000P（PKM_PRICE），其余 800 档卡片仍为 800P
const PKM_800_COST := 800
const PKM_PRICE := 1000
const PKM_800_CHANCE := 1.0 / 3.0
const PKM_KIT_NAME := "机枪手"
const PKM_KIT_DESC := "以 PKM 通用机枪为主武器的重火力压制套装。"
const PKM_KIT_MAGS := 2
const MOD_VERSION := "0.1.2"

var _gun_mesh: ArrayMesh = null
var _cover_mesh: ArrayMesh = null
var _mag_mesh: ArrayMesh = null
var _handle_mesh: ArrayMesh = null
var _belt_scene: PackedScene = null
var _muzzle_effect_ok: bool = false
var _rpd_hold_offset: Vector3 = Vector3(0.02, -0.27, 0.2)  # 原版 RPD 的 holding_offset（_register_weapon 时读取）
var _tracked: Dictionary = {}      # weapon instance id -> {root, pivot, at, angle, sprint}
var _belts: Dictionary = {}        # magazine instance id -> {root, pivot, ax, vx, az, vz, last_bullets}

# ---- 购买界面 800P 档随机刷新 ----
var _gm: Node = null
var _bm: Control = null
var _panel: Control = null
var _listings: Array = []
var _seen_police: Dictionary = {}  # slot -> 上次见过的警方侧 loadout 字典（引用比较，用于识别刷新）
var _seen_pair: Dictionary = {}    # slot -> 上次见过的 loadouts[slot] 数组（只有游戏真正刷新 800 档才会换成新数组）
var _globals: Node = null          # 缓存 /root/Globals、/root/Network，避免每帧节点查找
var _net: Node = null


func _ready() -> void:
	_globals = get_node_or_null("/root/Globals")
	_net = get_node_or_null("/root/Network")
	var mats := _make_materials()
	_gun_mesh = _load_glb_mesh(GUN_GLB, mats, "pkm_gun")
	_cover_mesh = _load_glb_mesh(COVER_GLB, mats, "pkm_cover")
	_mag_mesh = _load_glb_mesh(MAG_GLB, mats, "pkm_mag")
	_handle_mesh = _load_glb_mesh(HANDLE_GLB, mats, "pkm_handle")
	_belt_scene = _load_belt_scene(BELT_GLB, mats)
	if _gun_mesh == null:
		push_error("[SpPkm] 无法加载 PKM 模型：" + GUN_GLB)
		return
	print("[SpPkm] v%s PKM models loaded (gun surfaces=%d, cover=%s, mag=%s, handle=%s, belt=%s)" % [MOD_VERSION, _gun_mesh.get_surface_count(), str(_cover_mesh != null), str(_mag_mesh != null), str(_handle_mesh != null), str(_belt_scene != null)])
	set_process(false)   # 默认休眠：等 SPMod 回调 / 无 SPMod 时由 _activate() 打开
	_spmod_setup()


# SPMod 回调 true 时启用：注册枪声效果与 pkm / magazine_pkm、开始扫描/挂接购买菜单
func _activate() -> void:
	if _mod_active:
		return
	_mod_active = true
	_register_muzzle_effect()
	_register_items()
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
			(ol as Dictionary).erase(PKM_ID)
			(ol as Dictionary).erase(MAG_ID)
		var el = g.get("effect_list")
		if el != null and el is Dictionary:
			(el as Dictionary).erase(PKM_MUZZLE_EFFECT)
	_reset_buy_menu_state()
	_gm = null
	_bm = null
	_panel = null
	_listings.clear()
	_seen_police.clear()
	_seen_pair.clear()
	print("[SpPkm] deactivated (dormant)")


# ====================================================================================================
# 资源
# ====================================================================================================
func _make_materials() -> Dictionary:
	# 与游戏内 RPD（weapon_bubenka.tscn）的覆盖材质逐项一致，保证美术风格统一
	var metal := StandardMaterial3D.new()
	metal.resource_name = "gun_metal"
	metal.albedo_color = Color(0.34, 0.3092, 0.2822, 1.0)
	metal.metallic = 0.95
	metal.metallic_specular = 0.5
	metal.roughness = 0.5
	var wood := StandardMaterial3D.new()
	wood.resource_name = "gun_wood"
	wood.albedo_color = Color(0.3784, 0.2625, 0.1156, 1.0)
	wood.metallic = 0.0
	wood.metallic_specular = 0.4
	wood.roughness = 0.4
	# 弹链盒（橄榄绿）与黄铜弹链
	var olive := StandardMaterial3D.new()
	olive.resource_name = "box_olive"
	olive.albedo_color = Color(0.0953, 0.0953, 0.0343, 1.0)
	olive.metallic = 0.25
	olive.metallic_specular = 0.5
	olive.roughness = 0.6
	var brass := StandardMaterial3D.new()
	brass.resource_name = "brass"
	brass.albedo_color = Color(0.62, 0.33, 0.11, 1.0)
	brass.metallic = 0.9
	brass.metallic_specular = 0.5
	brass.roughness = 0.35
	return {"gun_metal": metal, "gun_wood": wood, "box_olive": olive, "brass": brass}


func _load_glb_mesh(path: String, mats: Dictionary, mesh_name: String) -> ArrayMesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		push_error("[SpPkm] append_from_file failed: %s err=%d" % [path, err])
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null:
		push_error("[SpPkm] generate_scene failed: " + path)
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
		push_error("[SpPkm] no mesh in " + path)
		scn.free()
		return null
	var out := ArrayMesh.new()
	out.resource_name = mesh_name
	for s in src.get_surface_count():
		var sm: Material = src.surface_get_material(s)
		var mname: String = "gun_metal"
		if sm != null and sm.resource_name != "":
			mname = sm.resource_name
		var st := SurfaceTool.new()
		st.create_from(src, s)
		var arr: Array = src.surface_get_arrays(s)
		if arr[Mesh.ARRAY_NORMAL] == null:
			st.generate_normals()
		st.set_material(mats.get(mname, mats["gun_metal"]))
		st.commit(out)
	scn.free()
	if out.get_surface_count() == 0:
		return null
	return out


## 加载带骨骼蒙皮的弹链 GLB，保留 Skeleton3D + Skin（不能像普通网格那样摊平成 ArrayMesh），
## 按材质名套用调色板材质后打成 PackedScene 模板（每个弹链盒实例各自 instantiate 一份独立骨骼）
func _load_belt_scene(path: String, mats: Dictionary) -> PackedScene:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		push_error("[SpPkm] append_from_file failed: %s err=%d" % [path, err])
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null:
		push_error("[SpPkm] generate_scene failed: " + path)
		return null
	var mi: MeshInstance3D = null
	var stack: Array = [scn]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			mi = n as MeshInstance3D
			break
		for c in n.get_children():
			stack.append(c)
	if mi == null:
		push_error("[SpPkm] no mesh in " + path)
		scn.free()
		return null
	var m: Mesh = mi.mesh
	for si in m.get_surface_count():
		var sm: Material = m.surface_get_material(si)
		var mname: String = "gun_metal"
		if sm != null and sm.resource_name != "":
			mname = sm.resource_name
		mi.set_surface_override_material(si, mats.get(mname, mats["gun_metal"]))
	var ps := PackedScene.new()
	var perr: int = ps.pack(scn)
	scn.free()
	if perr != OK:
		push_error("[SpPkm] failed to pack belt scene err=%d" % perr)
		return null
	return ps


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
# 注册独立新物品（pkm / magazine_pkm）
# ====================================================================================================
## 枪声：克隆 RPD 的枪口焰效果场景，只把 AudioStreamPlayer3D 的 stream 换成 PKM 实录音频随机容器，
## 3D 参数（unit_size=15 / max_db=3 / volume_db=0）与原版 RPD 枪声保持一致；注册为独立效果条目，原版不受影响。
func _register_muzzle_effect() -> void:
	_muzzle_effect_ok = false
	var g := get_node_or_null("/root/Globals")
	if g == null:
		return
	var el = g.get("effect_list")
	if el == null or not (el is Dictionary):
		return
	var rnd := AudioStreamRandomizer.new()
	rnd.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	rnd.random_pitch = SHOOT_PITCH_RANDOM
	rnd.random_volume_offset_db = 0.0
	var loaded := 0
	for i in range(1, 7):
		var path := "%s/pkm_shoot_%02d.ogg" % [SND_DIR, i]
		var st: AudioStream = null
		if FileAccess.file_exists(path):
			st = AudioStreamOggVorbis.load_from_file(path)
		if st == null:
			var r = load(path)
			if r is AudioStream:
				st = r
		if st != null:
			rnd.add_stream(-1, st)
			loaded += 1
	if loaded == 0:
		push_warning("[SpPkm] PKM gunshot samples missing under %s; PKM keeps the RPD gunshot" % SND_DIR)
		return
	var base = load(BASE_MUZZLE_SCENE)
	if base == null:
		return
	var inst = base.instantiate()
	if inst == null:
		return
	var patched := 0
	for c in inst.get_children():
		if c is AudioStreamPlayer3D:
			var ap := c as AudioStreamPlayer3D
			ap.stream = rnd
			ap.unit_size = 15.0
			ap.max_db = 3.0
			ap.volume_db = 0.0
			patched += 1
	if patched == 0:
		inst.free()
		return
	var ps := PackedScene.new()
	var err: int = ps.pack(inst)
	inst.free()
	if err != OK:
		push_error("[SpPkm] failed to pack PKM muzzle effect err=%d" % err)
		return
	(el as Dictionary)[PKM_MUZZLE_EFFECT] = ps
	_muzzle_effect_ok = true
	print("[SpPkm] registered PKM gunshot effect: %s (samples=%d, pitch_random=%.2f)" % [PKM_MUZZLE_EFFECT, loaded, SHOOT_PITCH_RANDOM])


func _register_items() -> void:
	var g := get_node_or_null("/root/Globals")
	if g == null:
		await get_tree().process_frame
		g = get_node_or_null("/root/Globals")
	if g == null:
		push_error("[SpPkm] Globals autoload missing")
		return
	var obj_list = g.get("object_list")
	if obj_list == null or not (obj_list is Dictionary):
		push_error("[SpPkm] Globals.object_list missing")
		return
	var d: Dictionary = obj_list
	if not d.has(PKM_ID):
		_register_weapon(d)
	if not d.has(MAG_ID):
		_register_magazine(d)


func _register_weapon(d: Dictionary) -> void:
	var base = load(BASE_WEAPON_SCENE)
	if base == null:
		push_error("[SpPkm] base weapon scene missing: " + BASE_WEAPON_SCENE)
		return
	var inst = base.instantiate()
	if inst == null:
		return
	# 换成 PKM 专用武器脚本（继承原版 weapon_belt_fed.gd，只重写拉栓序列）。
	# 注意：set_script 会把脚本变量全部重置为默认值，所以先快照场景里原有的脚本属性（id / recoil / slide_anim_parameter_path /
	# use_offhand / twist / 弹药类型 等），换完脚本后原样恢复，再做 PKM 的修改
	var wscript = load(WEAPON_SCRIPT)
	if wscript != null:
		var saved_props := {}
		for p in inst.get_property_list():
			if (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				saved_props[p.name] = inst.get(p.name)
		inst.set_script(wscript)
		for k in saved_props.keys():
			inst.set(k, saved_props[k])
	_rpd_hold_offset = inst.get("holding_offset")
	inst.set("id", PKM_ID)
	inst.set("inventory_name", PKM_NAME)
	inst.set("description", PKM_DESC)
	if "extra_description" in inst:
		inst.set("extra_description", "")
	var ip = inst.get_node_or_null("interaction_point")
	if ip != null:
		ip.set("title", PKM_NAME)   # 地上/桌面物品标签显示 PKM（原场景里写死为 RPD）
	inst.set("recoil", float(inst.get("recoil")) * RECOIL_SCALE)
	var new_recoil := float(inst.get("recoil"))
	# 单发伤害 ×1.45（实际结算倍率；原版 RPD 场景里的 1.2 从未生效，见 DAMAGE_SCALE 注释）
	inst.set("bullet_damage_multiplier", DAMAGE_SCALE)
	# 枪重 7.5 kg（物品重量 / 离手物理质量；carry_mass 保持 RPD 原值 3.0）
	inst.set("mass", PKM_MASS)
	if _muzzle_effect_ok:
		inst.set("muzzle_flash_effect", PKM_MUZZLE_EFFECT)
	inst.set("holding_offset", HOLD_OFFSET)
	inst.set("holding_rotation_offset", HOLD_ROT)
	inst.set("holding_aim_offset", AIM_OFFSET)
	inst.set("holding_aim_rotation_offset", AIM_ROT)
	var vm = inst.get("valid_magazine_ids")
	if vm is Array:
		(vm as Array).clear()
		(vm as Array).append(MAG_ID)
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
		push_error("[SpPkm] failed to pack PKM weapon scene err=%d" % err)
		return
	d[PKM_ID] = ps
	var fx_name := PKM_MUZZLE_EFFECT if _muzzle_effect_ok else "muzzle_flash_bubenka"
	print("[SpPkm] registered weapon item: %s (recoil=%s, mass=%s, dmg_mult=%s, muzzle_effect=%s, script=%s)" % [PKM_ID, str(new_recoil), str(PKM_MASS), str(DAMAGE_SCALE), fx_name, sname])


func _register_magazine(d: Dictionary) -> void:
	var base = load(BASE_MAG_SCENE)
	if base == null:
		push_error("[SpPkm] base magazine scene missing: " + BASE_MAG_SCENE)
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
		push_error("[SpPkm] failed to pack PKM magazine scene err=%d" % err)
		return
	d[MAG_ID] = ps
	print("[SpPkm] registered magazine item: " + MAG_ID)


# ====================================================================================================
# 场景补丁：把 pkm / magazine_pkm 的网格换成 PKM 低模，并给枪身加可开合的机匣盖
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
	if root.has_meta("sp_pkm_patched"):
		return
	var id = root.get("id")
	if id == null:
		return
	var sid := String(id)
	if sid == PKM_ID:
		_patch_gun_root(root)
	elif sid == MAG_ID:
		_patch_mag_root(root)


func _find_mi(root: Node, mesh_name: String, node_prefix: String) -> MeshInstance3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				if String(mi.mesh.resource_name) == mesh_name:
					return mi
				if String(mi.name).begins_with(node_prefix) and String(mi.mesh.resource_name) != "":
					if not String(mi.mesh.resource_name).begins_with("weapon_bubenka_magazine") or mesh_name.begins_with("weapon_bubenka_magazine"):
						return mi
		for c in n.get_children():
			stack.append(c)
	return null


## 把网格节点的局部变换设为「渲染结果 = 武器根节点局部系下的 RAW_TO_ROOT * 原始网格坐标」，
## 这样去掉蒙皮后模型仍与武器的挂点（muzzle_point / magazine_point 等）严格对齐。
func _apply_root_frame(mi: MeshInstance3D, root: Node) -> void:
	if not (root is Node3D) or not (mi.get_parent() is Node3D):
		return
	var root_xf: Transform3D = (root as Node3D).global_transform
	var parent_xf: Transform3D = (mi.get_parent() as Node3D).global_transform
	mi.transform = parent_xf.affine_inverse() * root_xf * RAW_TO_ROOT


func _clear_overrides(mi: MeshInstance3D) -> void:
	for i in mi.get_surface_override_material_count():
		mi.set_surface_override_material(i, null)


func _patch_gun_root(root: Node) -> void:
	if _gun_mesh == null:
		return
	var mi := _find_mi(root, "weapon_bubenka", "weapon_bubenka")
	if mi == null:
		return
	root.set_meta("sp_pkm_patched", true)
	_clear_overrides(mi)
	mi.mesh = _gun_mesh
	mi.skin = null
	mi.skeleton = NodePath("")
	_apply_root_frame(mi, root)
	mi.visible = true
	# 原 RPD 的 belt1 / belt2 弹链网格：节点保留（weapon_belt_fed.gd 在 _ready 里缓存引用），只清空网格并隐藏
	for c in mi.get_children():
		if c is MeshInstance3D:
			var cm := c as MeshInstance3D
			if String(cm.name).begins_with("belt"):
				cm.mesh = null
				cm.visible = false
	# 机匣盖：作为枪身网格的子节点，顶点仍在原始网格坐标系，绕前端铰链旋转
	var pivot: Node3D = null
	var handle_pivot: Node3D = null
	if _cover_mesh != null:
		pivot = Node3D.new()
		pivot.name = "SpPkmCoverPivot"
		var cover := MeshInstance3D.new()
		cover.name = "SpPkmCover"
		cover.mesh = _cover_mesh
		pivot.add_child(cover)
		mi.add_child(pivot)
		pivot.transform = _cover_xf(0.0)
	# 拉机柄 / 拉机杆：单独网格挂在枪身网格下（同一原始网格坐标系），随 slide_blend 沿 raw -Z 平移
	if _handle_mesh != null:
		handle_pivot = Node3D.new()
		handle_pivot.name = "SpPkmHandlePivot"
		var hmi := MeshInstance3D.new()
		hmi.name = "SpPkmHandle"
		hmi.mesh = _handle_mesh
		handle_pivot.add_child(hmi)
		mi.add_child(handle_pivot)
		handle_pivot.transform = _handle_xf(0.0)
	# 拉栓握持点：新建 PKM 自己的握柄点 pkm_rack_point（PKM 拉机柄上）与后拉到底点 pkm_rack_point_back；
	# 不改原版 rack_point 节点（原场景在入树时会把它的变换重置回 RPD 的值），pkm_weapon.gd 优先使用这两个新标记
	for mk in [["pkm_rack_point", RACK_POS], ["pkm_rack_point_back", RACK_POS + Vector3(0.0, -RACK_TRAVEL, 0.0)]]:
		var mnode = root.get_node_or_null(mk[0])
		if mnode == null:
			mnode = Marker3D.new()
			mnode.name = mk[0]
			root.add_child(mnode)
		(mnode as Node3D).position = mk[1]
		(mnode as Node3D).rotation = RACK_ROT
	var at := root.get_node_or_null("anim_slide_manager")
	_tracked[root.get_instance_id()] = {"root": root, "pivot": pivot, "handle": handle_pivot, "at": at, "angle": 0.0, "slide": -1.0}
	print("[SpPkm] patched PKM weapon (%s, rack_point=%s)" % [str(root.name), str(RACK_POS)])


func _patch_mag_root(root: Node) -> void:
	if _mag_mesh == null:
		return
	var mi := _find_mi(root, "weapon_bubenka_magazine_closed", "weapon_bubenka_magazine")
	if mi == null:
		return
	root.set_meta("sp_pkm_patched", true)
	_clear_overrides(mi)
	mi.mesh = _mag_mesh
	mi.skin = null
	mi.skeleton = NodePath("")
	_apply_root_frame(mi, root)
	mi.visible = true
	# 弹链：蒙皮骨骼链挂在 pivot 下（与弹链盒网格同一原始网格坐标系），未上弹时做绳索物理、上弹后固定 + 抖动
	var belt_ok := false
	if _belt_scene != null:
		var bp := Node3D.new()
		bp.name = "SpPkmBeltPivot"
		var bnode: Node = _belt_scene.instantiate()
		if bnode != null:
			bp.add_child(bnode)
			mi.add_child(bp)
			bp.transform = _belt_xf(0.0, 0.0)
			var skel := _find_skeleton(bnode)
			if skel != null and skel.get_bone_count() >= BELT_BONE_COUNT:
				var rest := PackedVector3Array()
				for p in BELT_PATH:
					rest.append(p)
				_belts[root.get_instance_id()] = {
					"root": root, "mi": mi, "pivot": bp, "skel": skel,
					"rest": rest, "pts": rest.duplicate(), "prev": rest.duplicate(),
					"ax": 0.0, "vx": 0.0, "az": 0.0, "vz": 0.0,
					"last_bullets": -1, "has_xf": false, "attached": false,
				}
				belt_ok = true
			else:
				push_warning("[SpPkm] belt skeleton missing/short; belt stays rigid")
	print("[SpPkm] patched PKM magazine (%s, belt=%s)" % [str(root.name), str(belt_ok)])


## 机匣盖在枪身网格局部系（原始网格坐标）里的变换：绕 HINGE 处的 +X 轴旋转 angle_deg 度
func _cover_xf(angle_deg: float) -> Transform3D:
	var b := Basis(Vector3(1, 0, 0), deg_to_rad(angle_deg))
	return Transform3D(b, HINGE - b * HINGE)


## 拉机柄 / 拉机杆在原始网格坐标系里的变换：随枪机行程 blend（0=闭锁在前，1=后坐到底）沿 raw -Z 平移
func _handle_xf(blend: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -HANDLE_TRAVEL * clampf(blend, 0.0, 1.0)))


## 弹链在原始网格坐标系里的变换：绕支点 BELT_PIVOT 先绕 raw X 轴摆 ax、再绕 raw Z 轴扭 az
func _belt_xf(ax: float, az: float) -> Transform3D:
	var b := Basis(Vector3(0, 0, 1), az) * Basis(Vector3(1, 0, 0), ax)
	return Transform3D(b, BELT_PIVOT - b * BELT_PIVOT)


## 机匣盖 / 持枪姿势每帧更新：按 anim_slide_manager 的 cover/blend_position 驱动铰链旋转；不瞄准时把 holding_offset 同步为 RPD 原值
func _update_covers() -> void:
	if _tracked.is_empty():
		return
	var dead: Array = []
	for key in _tracked:
		var t: Dictionary = _tracked[key]
		var root = t.get("root")
		var pivot = t.get("pivot")
		if not is_instance_valid(root):
			dead.append(key)
			continue
		var at = t.get("at")
		if is_instance_valid(pivot):
			var blend := 0.0
			if at != null and is_instance_valid(at):
				var v = at.get("parameters/cover/blend_position")
				if v != null:
					blend = clampf(float(v), 0.0, 1.0)
			var ang := blend * COVER_OPEN_DEG
			if absf(ang - float(t.get("angle", 0.0))) > 0.01:
				t["angle"] = ang
				(pivot as Node3D).transform = _cover_xf(ang)
		var hp = t.get("handle")
		if is_instance_valid(hp) and at != null and is_instance_valid(at):
			var sv = at.get("parameters/slide/blend_position")
			var sb := 0.0
			if sv != null:
				sb = clampf(float(sv), 0.0, 1.0)
			if absf(sb - float(t.get("slide", -1.0))) > 0.002:
				t["slide"] = sb
				(hp as Node3D).transform = _handle_xf(sb)
		_update_hold_pose(t, root)
	for k in dead:
		_tracked.erase(k)


## 不瞄准持枪（站立不动 / 走路 / 奔跑）一律使用原版 RPD 的持枪位置（_rpd_hold_offset，启动时从 bubenka 场景读取），
## 与奔跑时、也与原版 RPD 完全一致；瞄准时 arm_manager 改用 holding_aim_offset，不受这里影响
func _update_hold_pose(t: Dictionary, root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var want: Vector3 = _rpd_hold_offset
	if root.get("holding_offset") != want:
		root.set("holding_offset", want)


func _process(delta: float) -> void:
	if not _mod_active:
		return
	_update_covers()
	_poll_buy_menu()


func _physics_process(delta: float) -> void:
	_update_belts(delta)


## 弹链物理/抖动（物理帧更新）：
##   - 通过 magazine 的 anchor（挂到枪上时的 magazine_point）判断是否已上弹：anchor 的父节点是带 bullets_left 的武器 = 已上弹；
##   - 未上弹：绳索（verlet）物理，整条弹链受重力垂落，盒体 AABB 碰撞；
##   - 已上弹：骨骼回到原始姿态（固定），pivot 绕 BELT_PIVOT 做小角度弹簧摆动 —— 射击冲量（bullets_left 减少）+
##     武器位姿变化算出的惯性带动（枪械晃动时微微抖动）
func _update_belts(delta: float) -> void:
	if _belts.is_empty():
		return
	var dt := clampf(delta, 0.0005, 0.033)
	var dead: Array = []
	for key in _belts:
		var b: Dictionary = _belts[key]
		var root = b.get("root")
		var pivot = b.get("pivot")
		var mi = b.get("mi")
		var skel: Skeleton3D = b.get("skel")
		if not is_instance_valid(root) or not is_instance_valid(pivot) or not is_instance_valid(mi) or skel == null or not is_instance_valid(skel):
			dead.append(key)
			continue
		var wpn = null
		var anc = root.get("anchor")
		if anc != null and is_instance_valid(anc):
			var par = anc.get_parent()
			if par != null and par.get("bullets_left") != null:
				wpn = par
		var ax := float(b.get("ax", 0.0))
		var vx := float(b.get("vx", 0.0))
		var az := float(b.get("az", 0.0))
		var vz := float(b.get("vz", 0.0))
		var was_attached := bool(b.get("attached", false))
		if wpn != null:
			# ---- 已上弹：骨骼固定回模型原始姿态，pivot 做小幅弹簧摆动 ----
			if not was_attached:
				_reset_belt_bones(skel)
			b["attached"] = true
			var bl := int(wpn.get("bullets_left"))
			var last := int(b.get("last_bullets", -1))
			if last >= 0 and bl < last:
				vx += BELT_KICK_X * randf_range(0.8, 1.25)
				vz += BELT_KICK_Z * randf_range(-1.0, 1.0)
			b["last_bullets"] = bl
			var lag_x := 0.0
			var lag_z := 0.0
			var xf: Transform3D = (wpn as Node3D).global_transform
			if bool(b.get("has_xf", false)):
				var lxf: Transform3D = b.get("last_xf", Transform3D.IDENTITY)
				var prev_lin: Vector3 = b.get("last_lin", Vector3.ZERO)
				var wb: Basis = xf.basis.orthonormalized()
				var wbinv: Basis = wb.inverse()
				var lin_local: Vector3 = wbinv * ((xf.origin - lxf.origin) / dt)
				var acc_local: Vector3 = (lin_local - prev_lin) / dt
				var dq: Quaternion = wb * lxf.basis.orthonormalized().inverse()
				if dq.w < 0.0:
					dq = Quaternion(-dq.x, -dq.y, -dq.z, -dq.w)
				var sv := Vector3(dq.x, dq.y, dq.z)
				var sh := sv.length()
				var ang_local := Vector3.ZERO
				if sh > 1e-6:
					var ang := 2.0 * atan2(sh, dq.w)
					ang_local = wbinv * (sv / sh * (ang / dt))
				# 武器根局部系：x 右、y 前、z 上；raw X = -root X（左右轴），raw Z = +root Y（前后轴）
				lag_x = clampf(acc_local.y * BELT_LAG_ACC + ang_local.x * BELT_LAG_ANG, -BELT_LAG_MAX, BELT_LAG_MAX)
				lag_z = clampf(acc_local.x * BELT_LAG_ACC + ang_local.y * BELT_LAG_ANG, -BELT_LAG_MAX, BELT_LAG_MAX)
				b["last_lin"] = lin_local
			b["last_xf"] = xf
			b["has_xf"] = true
			vx += (lag_x - BELT_SPRING_K * ax - BELT_SPRING_C * vx) * dt
			vz += (lag_z - BELT_SPRING_K * az - BELT_SPRING_C * vz) * dt
			ax += vx * dt
			az += vz * dt
			b["ax"] = ax; b["vx"] = vx; b["az"] = az; b["vz"] = vz
			(pivot as Node3D).transform = _belt_xf(ax, az)
		else:
			# ---- 未上弹：绳索物理自由垂落 ----
			if was_attached:
				var rest0: PackedVector3Array = b.get("rest", PackedVector3Array())
				b["pts"] = rest0.duplicate()
				b["prev"] = rest0.duplicate()
				b["ax"] = 0.0; b["vx"] = 0.0; b["az"] = 0.0; b["vz"] = 0.0
				(pivot as Node3D).transform = _belt_xf(0.0, 0.0)
			b["attached"] = false
			b["last_bullets"] = -1
			b["has_xf"] = false
			_simulate_belt_rope(b, mi, skel, dt)
	for k in dead:
		_belts.erase(k)


## 绳索（verlet）模拟 + 写回骨骼姿态：点 0（盒顶出口）与点 BELT_PIN_J（盒口 junction）固定，其余点受重力、盒体 AABB 碰撞、段长约束
func _simulate_belt_rope(b: Dictionary, mi, skel: Skeleton3D, dt: float) -> void:
	var pts: PackedVector3Array = b["pts"]
	var prev: PackedVector3Array = b["prev"]
	var rest: PackedVector3Array = b["rest"]
	var n := pts.size() - 1
	var gb: Basis = (mi as Node3D).global_transform.basis.orthonormalized()
	var g_local: Vector3 = gb.inverse() * Vector3(0.0, -1.0, 0.0) * BELT_GRAVITY
	var gdt: Vector3 = g_local * dt * dt
	var pad := Vector3(BELT_BOX_PAD, BELT_BOX_PAD, BELT_BOX_PAD)
	var mn: Vector3 = BELT_BOX_MIN - pad
	var mx: Vector3 = BELT_BOX_MAX + pad
	for i in range(1, n + 1):
		if i == BELT_PIN_J:
			pts[i] = rest[i]
			prev[i] = rest[i]
			continue
		var cur := pts[i]
		var vel := (cur - prev[i]) * BELT_ROPE_DAMP
		prev[i] = cur
		pts[i] = _belt_push_out_box(cur + vel + gdt, mn, mx)
	for it in BELT_ROPE_ITER:
		pts[0] = rest[0]
		pts[BELT_PIN_J] = rest[BELT_PIN_J]
		for i in range(0, n):
			var a := pts[i]
			var c := pts[i + 1]
			var d := c - a
			var l := d.length()
			var want := (rest[i + 1] - rest[i]).length()
			if l < 1e-6:
				continue
			var diff := (l - want) / l
			var pin_a := (i == 0 or i == BELT_PIN_J)
			var pin_c := ((i + 1) == BELT_PIN_J)
			if pin_a and not pin_c:
				pts[i + 1] = c - d * diff
			elif pin_c and not pin_a:
				pts[i] = a + d * diff
			elif not pin_a and not pin_c:
				pts[i] = a + d * (diff * 0.5)
				pts[i + 1] = c - d * (diff * 0.5)
		# 距离约束会把点拉回盒体内，每轮约束后再做一次盒体碰撞
		for i in range(1, n + 1):
			if i == BELT_PIN_J:
				continue
			pts[i] = _belt_push_out_box(pts[i], mn, mx)
	b["pts"] = pts
	b["prev"] = prev
	# 骨骼姿态：Godot 的 bone pose 是相对父骨骼的局部变换（默认 = rest 局部变换），global = parent_global * pose；
	# 目标全局姿态 = 最短弧旋转 R(静止段方向→模拟段方向) * 骨骼静止全局姿态，再换算成局部旋转（位置保持 rest 原点，骨链自动相连）
	var parent_basis := Basis.IDENTITY
	for i in BELT_BONE_COUNT:
		var rd := (rest[i + 1] - rest[i]).normalized()
		var cd := pts[i + 1] - pts[i]
		if cd.length_squared() < 1e-10:
			cd = rd
		cd = cd.normalized()
		var desired: Basis = Basis(Quaternion(rd, cd)) * skel.get_bone_global_rest(i).basis
		var local_basis: Basis = parent_basis.inverse() * desired
		skel.set_bone_pose_rotation(i, local_basis.get_rotation_quaternion())
		parent_basis = desired


## 把落在弹链盒碰撞盒（AABB，已外扩 pad）内的点推到最近的一个面上；在盒外则原样返回
func _belt_push_out_box(p: Vector3, mn: Vector3, mx: Vector3) -> Vector3:
	if p.x <= mn.x or p.x >= mx.x or p.y <= mn.y or p.y >= mx.y or p.z <= mn.z or p.z >= mx.z:
		return p
	var dx0 := p.x - mn.x
	var dx1 := mx.x - p.x
	var dy0 := p.y - mn.y
	var dy1 := mx.y - p.y
	var dz0 := p.z - mn.z
	var dz1 := mx.z - p.z
	var m := minf(minf(dx0, dx1), minf(minf(dy0, dy1), minf(dz0, dz1)))
	if m == dx0:
		p.x = mn.x
	elif m == dx1:
		p.x = mx.x
	elif m == dy0:
		p.y = mn.y
	elif m == dy1:
		p.y = mx.y
	elif m == dz0:
		p.z = mn.z
	else:
		p.z = mx.z
	return p


func _reset_belt_bones(skel: Skeleton3D) -> void:
	if skel.has_method("reset_bone_poses"):
		skel.reset_bone_poses()
		return
	for i in BELT_BONE_COUNT:
		var r: Transform3D = skel.get_bone_rest(i)
		skel.set_bone_pose_rotation(i, r.basis.get_rotation_quaternion())
		skel.set_bone_pose_position(i, r.origin)


# ====================================================================================================
# 购买界面：800P 档（kit_listing4，cost=800）警方侧「纯随机刷新」
#   - 原版 800 档警方奖池：1.0.6 为 special_commander(groza) / special_sniper(svds) 各 1/2；
#     1.0.7 起 special_commander 主武器随机 groza 或 rpk（新武器 RPK），special_sniper(svds) 不变；
#   - 主机在每次 800 档刷新（gamemode.loadouts[3][1] 被重新赋值）时以 PKM_800_CHANCE 概率把警方侧换成
#     PKM 套装（主武器 pkm、2 个 magazine_pkm，其余副武器/弹药/道具沿用本次原套装）；rpk 与原版其它结果同等对待
#     （未被替换时保持 rpk，卡片价格复位 800P），三套各约 1/3；
#   - 仅警方侧、仅 800 档生效；匪帮侧与其他档位完全不变；不提供任何手动切换。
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
		_bm = null
		_panel = null
		_listings.clear()
		_seen_police.clear()
		_seen_pair.clear()
	# 主机：人质模式看 800 档警方侧；团队死斗 / 人质练习看 4 张免费卡的警方侧；竞技场由 SpPsg1 统一掷骰后回调
	var kind := _gm_kind()
	if kind == "gamemode_tdm" or kind == "gamemode_practice":
		_poll_host_roll_free(gm)
	elif kind == "gamemode_arena":
		return
	else:
		_poll_host_roll_800(gm)


func _reset_buy_menu_state() -> void:
	if _gm == null and _panel == null:
		return
	_gm = null
	_bm = null
	_panel = null
	_listings.clear()
	_seen_police.clear()
	_seen_pair.clear()


func _listing_color(l) -> Color:
	if l == null or not is_instance_valid(l):
		return Color.WHITE
	var banner = l.get("desc_banner")
	if banner != null and is_instance_valid(banner):
		return (banner as ColorRect).color
	return Color.WHITE


## 以本次原始套装为底：主武器换成 PKM、主武器弹药换成 PKM_KIT_MAGS 个弹链盒；副武器/其弹药/道具不变
func _build_pkm_loadout(base_lo: Dictionary) -> Dictionary:
	var out := {}
	var secondary := ""
	if base_lo.has(0) and base_lo[0] is Array and (base_lo[0] as Array).size() > 1:
		secondary = String((base_lo[0] as Array)[1])
	out[0] = [PKM_ID, secondary]
	var mags: Array = []
	for i in PKM_KIT_MAGS:
		mags.append(MAG_ID)
	out[1] = mags
	var s2: Array = []
	if base_lo.has(2) and base_lo[2] is Array:
		s2 = (base_lo[2] as Array).duplicate()
	out[2] = s2
	var s3: Array = []
	if base_lo.has(3) and base_lo[3] is Array:
		s3 = (base_lo[3] as Array).duplicate()
	out[3] = s3
	return out


func _poll_host_roll_800(gm) -> void:
	# 快速路径：只有游戏真正刷新 800 档（initialize_specific_kit 把 loadouts[3] 赋成新的 [bandit, police] 数组）才掷骰；
	# 1P78 模组在狙击手卡片上切换 SVD 变体是原地改 pair[1]（pair 数组引用不变），不视为刷新，避免把变体顶掉。
	# 引用没变时这里只做几次字典/数组取值就返回，不做任何节点查找。
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	var pair = (los as Dictionary).get(3)
	if not (pair is Array) or (pair as Array).size() < 2:
		return
	if _seen_pair.has(3) and is_same(_seen_pair[3], pair):
		return
	var pol = (pair as Array)[1]
	if not (pol is Dictionary):
		return
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null or not bool(_net.get("is_host")):
		return
	var l4 = _listing_800()
	if l4 == null:
		return
	var cost_v = l4.get("cost")
	# 800 档卡在警方切成 1P78 瞄具版 SVD 或 PKM 卡片时为 1000，仍视为 800 档
	if cost_v == null or (int(cost_v) != PKM_800_COST and int(cost_v) != PKM_PRICE):
		return
	_seen_pair[3] = pair
	if _seen_police.has(3) and is_same(_seen_police[3], pol):
		return
	_seen_police[3] = pol
	var p_id := ""
	if pol.has(0) and pol[0] is Array and (pol[0] as Array).size() > 0:
		p_id = String((pol[0] as Array)[0])
	if p_id == "" or p_id == PKM_ID:
		return
	if randf() >= PKM_800_CHANCE:
		# 本回合警方不是 PKM（含 1.0.7 新增的 rpk）：若本端卡片残留上一回合 PKM / 1P78 的 1000P，恢复为基础价 800P
		# （买菜单面板关闭时 SpSvd1p78 不会扫描卡片，这里兜底）
		if _local_team_index() == 1:
			_ensure_base_price(l4)
		print("[SpPkm] 800 kit refresh: police stays %s" % p_id)
		return
	var pkm_lo := _build_pkm_loadout(pol)
	(pair as Array)[1] = pkm_lo
	(los as Dictionary)[3] = pair
	_seen_police[3] = pkm_lo
	var col := _listing_color(l4)
	print("[SpPkm] 800 kit refresh: police rolled PKM (was %s)" % p_id)
	_net.call("send", -1, self, "RPC_sp_pkm_state", [3, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col, 1])
	if _local_team_index() == 1:
		_apply_pkm_card(3, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col)


## 匪方 800 档（v0.2.1）：由 SpPsg1 掷骰（HK PSG-1 / PKM / RPD 各约 1/3），命中 PKM 时调用。
## base_lo 为本次匪方 800 原始套装，pair 为 [匪方, 警方] 数组。
func sp_bandit_apply_800(gm, slot: int, pair, base_lo: Dictionary) -> void:
	var pkm_lo := _build_pkm_loadout(base_lo)
	if pair is Array and (pair as Array).size() >= 2:
		(pair as Array)[0] = pkm_lo
	var los = gm.get("loadouts")
	if los != null and los is Dictionary:
		(los as Dictionary)[slot] = pair
	var col := _listing_color(_listing_slot(slot))
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net != null:
		net.call("send", -1, self, "RPC_sp_pkm_state", [slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col, 0])
	if _local_team_index() == 0:
		_apply_pkm_card(slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col)


# ====================================================================================================
# 免费刷新模式适配：团队死斗 / 人质练习（警方侧每张卡 1/3 →「机枪手」）+ 竞技场回调
# ====================================================================================================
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


func _apply_pkm_listing(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var l = _listing_slot(slot)
	if l == null:
		return
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)


func _free_side_local(side: int) -> bool:
	return side < 0 or _local_team_index() == side


## 统一状态广播（v0.2.1）：side = 0 匪方 / 1 警方；slot 3 且为 800 档卡片时走 _apply_pkm_card（1000P），其余走免费卡 _apply_pkm_listing
func RPC_sp_pkm_state(remote_id: int, slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color, side: int) -> void:
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net == null:
		return
	if not bool(net.call("is_member_host", remote_id)):
		return
	if not _free_side_local(side):
		return
	# 同步本端的 loadouts 副本（客户端保持与主机一致；主机本地广播为幂等）
	if side >= 0 and side <= 1:
		var gm = _cur_gm()
		if gm != null:
			var los = gm.get("loadouts")
			if los != null and los is Dictionary and (los as Dictionary).has(slot):
				var pr = (los as Dictionary)[slot]
				if pr is Array and (pr as Array).size() >= 2:
					(pr as Array)[side] = loadout
					(los as Dictionary)[slot] = pr
		if side == 1:
			_seen_police[slot] = loadout
	if slot == 3:
		var l4 = _listing_800()
		var cv = l4.get("cost") if l4 != null else null
		if cv != null and (int(cv) == PKM_800_COST or int(cv) == PKM_PRICE):
			_apply_pkm_card(slot, loadout, kit_name, kit_desc, kit_color)
			return
	_apply_pkm_listing(slot, loadout, kit_name, kit_desc, kit_color)


func _free_host_ready(gm):
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return null
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
	if _net == null or not bool(_net.get("is_host")):
		return null
	return los


## 同一次刷新里其它槽位的警方卡是否已经出现指定模组武器（免费卡每回合 4 张全部换新，用当前 loadouts 判断即可）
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


func _poll_host_roll_free(gm) -> void:
	var los = _free_host_ready(gm)
	if los == null:
		return
	for s in 4:
		var pair = (los as Dictionary).get(s)
		if not (pair is Array) or (pair as Array).size() < 2:
			continue
		var pol = (pair as Array)[1]
		if not (pol is Dictionary):
			continue
		if _seen_police.has(s) and is_same(_seen_police[s], pol):
			continue
		_seen_police[s] = pol
		var p_id := ""
		if pol.has(0) and pol[0] is Array and (pol[0] as Array).size() > 0:
			p_id = String((pol[0] as Array)[0])
		if p_id == "" or p_id == PKM_ID or p_id == "svds_1p78" or p_id == "ks23":
			continue
		# v1.7.0：同一次刷新里 PKM 最多占 1 张卡（避免多张 PKM 挤掉原版卡）
		if _other_slot_primary(los, s, 1, PKM_ID):
			continue
		if randf() >= PKM_800_CHANCE:
			continue
		var pkm_lo := _build_pkm_loadout(pol)
		(pair as Array)[1] = pkm_lo
		(los as Dictionary)[s] = pair
		_seen_police[s] = pkm_lo
		var col := _listing_color(_listing_slot(s))
		_net.call("send", -1, self, "RPC_sp_pkm_state", [s, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col, 1])
		if _free_side_local(1):
			_apply_pkm_listing(s, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col)


## 免费卡（团队死斗 / 人质练习 / 竞技场）：把 slot 的指定阵营侧换成 PKM 套装并广播（side=0 匪方 / 1 警方）。
## v0.2.1 起 PKM 警匪双方刷新：匪方免费卡由 SpPsg1 掷骰命中 PKM 时以 side=0 调用本函数。
func sp_free_apply_slot(gm, slot: int, pair, side: int, base_lo: Dictionary) -> void:
	var pkm_lo := _build_pkm_loadout(base_lo)
	if pair is Array and (pair as Array).size() >= 2:
		(pair as Array)[side] = pkm_lo
	var los = gm.get("loadouts")
	if los != null and los is Dictionary:
		(los as Dictionary)[slot] = pair
	if side == 1:
		_seen_police[slot] = pkm_lo
	var col := _listing_color(_listing_slot(slot))
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net != null:
		net.call("send", -1, self, "RPC_sp_pkm_state", [slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col, side])
	if _free_side_local(side):
		_apply_pkm_listing(slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col)


# 竞技场（全员匪方）：由 SpPsg1 的统一掷骰命中「机枪手」时调用；side=0（全员匪方）广播
func sp_arena_apply_slot(gm, slot: int, pair, base_lo: Dictionary) -> void:
	var pkm_lo := _build_pkm_loadout(base_lo)
	(pair as Array)[0] = pkm_lo
	(pair as Array)[1] = pkm_lo
	var los = gm.get("loadouts")
	if los != null and los is Dictionary:
		(los as Dictionary)[slot] = pair
	var col := _listing_color(_listing_slot(slot))
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
		_net = net
	if net != null:
		net.call("send", -1, self, "RPC_sp_pkm_state", [slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col, 0])
	if _free_side_local(0):
		_apply_pkm_listing(slot, pkm_lo, PKM_KIT_NAME, PKM_KIT_DESC, col)


## 800 档 PKM 卡片（slot 3）：写入卡片并把售价设为 PKM_PRICE（1000P；原版 RPC_select_kit 按 cost 扣费）
func _apply_pkm_card(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	if slot != 3:
		return
	var l = _listing_800()
	if l == null:
		return
	var cost_v = l.get("cost")
	if cost_v == null or (int(cost_v) != PKM_800_COST and int(cost_v) != PKM_PRICE):
		return
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)
	_set_card_cost(l, PKM_PRICE)


## 设置卡片价格与显示文本（kit_listing 的 cost 变量 + price_label）
func _set_card_cost(l, price: int) -> void:
	if l == null or not is_instance_valid(l):
		return
	l.set("cost", price)
	var pl = l.get_node_or_null("bg/price_banner/price_label")
	if pl != null and pl is Label:
		(pl as Label).text = "%sP" % price


## 800 档非 PKM 卡片售价复位为 800P（上一回合若是 PKM 或 1P78 版 SVD，卡片 cost 会残留 1000）
func _ensure_base_price(l) -> void:
	if l == null or not is_instance_valid(l):
		return
	var cost_v = l.get("cost")
	if cost_v != null and int(cost_v) == PKM_PRICE:
		_set_card_cost(l, PKM_800_COST)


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
