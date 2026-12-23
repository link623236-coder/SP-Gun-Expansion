extends Node
## SpSvd1p78: adds a NEW police-only scoped SVD item ("svds_1p78") with the 1P78-1 scope + dovetail mount + eyecup,
## registers it in Globals.object_list and hooks the buy-menu kit card so police can switch between the standard SVD
## and the 1P78 scoped variant (host-authoritative, synced through Network.send). The vanilla SVD is left untouched.
##
## NOTE: the game's object spawner renames spawned item roots (e.g. "weapon_svds_123456"), so the weapon is
## identified by its item id (weapon.get("id")), never by the root node name.

const SCOPE_PATH := "res://mods/sp_svd_1p78/1p78-1_scope.glb"
const MOUNT_PATH := "res://mods/sp_svd_1p78/1p78-1_dovetail_mount.glb"
const EYECUP_PATH := "res://mods/sp_svd_1p78/1p78-1_eyecup.glb"
const HUNTER_SCENE := "res://objects/items/weapons/weapon_hunter.tscn"
const RETICLE_PATH := "res://mods/sp_svd_1p78/1p78-1_reticle.png"
# eyecup sits on the eyepiece (scope-local frame, same as 1p78-1_scope.glb authored coords)
const EYECUP_POS := Vector3(0.0, 0.0326, -0.0444)
# placement in SVD mesh-local space (Skeleton3D space)
const SCOPE_POS := Vector3(0.003, 0.1829, 0.062)
const MOUNT_POS := Vector3(0.0268, 0.0703, 0.123)
# whole assembly (scope + mount + eyecup) is scaled down about PIVOT (a point on the mount rail clamp, skeleton space)
const ASSEMBLY_SCALE := 0.85
const PIVOT := Vector3(0.0333, -0.123, 0.0503)

# ---- scope view (aiming) rig, expressed in the 1P78 scope model frame (+Z forward, +Y up) ----
const EYEPIECE_Z := -0.0438          # quad plane: just inside the eyepiece mouth, in front of the glass discs
const SCOPE_AXIS_Y := 0.0326
const QUAD_WIDTH := 0.0300           # viewport quad width in model units (the eyecup throat clips it round)
const HUNTER_QUAD_WIDTH := 0.040912  # hunter's original quad width (mesh aabb x)
const EYE_BACK := 0.128              # zoom_point distance behind the eyepiece along scope axis (model units); farther = longer eye relief
const SCOPE_CAM_FOV := 4.5           # viewport camera fov: tuned so the 1P78 sight picture matches the vanilla hunter scope
                                     # (~3.5x vs the ADS camera at 40 deg / ~9x vs the normal 85 deg view; hunter cam fov is 6 deg)
const SCOPE_VIEW_FORWARD := 0.30     # viewport camera sits this far ahead of the eyepiece along scope axis
const SCOPE_ZOOM_FOV := 40.0
# bore-to-sight zeroing: the scope axis sits SIGHT_ABOVE_BORE metres above the bore; bullets leave the muzzle along
# the gun axis, so the scope picture is pitched down by atan(SIGHT_ABOVE_BORE / ZERO_DIST) to meet the bore line at ZERO_DIST.
const SIGHT_ABOVE_BORE := 0.1167     # sight axis (scope tube centre) above the bore axis in weapon space (metres)
const ZERO_DIST := 100.0             # zeroing distance in metres
# reticle overlay: height as a fraction of the 256px viewport, and the chevron tip inside the texture (normalized)
const RETICLE_FRAC := 0.50
const RETICLE_TIP_U := 0.5
const RETICLE_TIP_V := 0.5
# SVD recoil reduction (weapon.recoil is the per-shot recoil strength; original 11.0) - scoped variant only
const RECOIL_SCALE := 0.30
const GRIP_STRENGTH_FIX := 42.0   # 42×1.2=50.4 → 每物理帧只走 0.84（严格收敛；50×1.2=60 正好 1.0 临界，开火后枪身来回弹=抖枪）
const GRIP_ROT_DAMP := 14.0        # 武器角速度阻尼：开火冲量后的摆动快速衰减
const MOD_VERSION := "0.1.1"

# ---- new scoped SVD item (registered at runtime as a packed copy of weapon_svds.tscn) ----
const SCOPED_ID := "svds_1p78"
const SCOPED_INVENTORY_NAME := "SVD 1P78"
const SCOPED_DESC := "加装了 1P78-1 光学瞄准镜的德拉贡诺夫狙击步枪。"
# NOTE: no extra_description on purpose - the held-item HUD must not list attachment names.
const TEAM_POLICE := 2
const KIT_LISTING_NAMES := ["kit_listing", "kit_listing2", "kit_listing3", "kit_listing4"]
const VARIANT_ATTACHMENTS := ["1P78-1 2.8× 光学瞄准镜", "加高燕尾槽底座", "橡胶眼罩"]

var _scope_tpl: PackedScene = null
var _mount_tpl: PackedScene = null
var _eyecup_tpl: PackedScene = null
var _hunter_tpl: Node = null
var _rig_quad_tpl: Node3D = null
var _rig_back_tpl: Node3D = null
var _reticle_tex: Texture2D = null
var _rigs: Array = []
var _globals: Node = null          # 缓存 /root/Globals、/root/Network，避免每帧节点查找
var _net: Node = null
const SCOPED_PRICE := 1000         # 带 1P78 瞄具版的 SVD 在 800P 档卡片上的售价
var _ui_key: String = ""           # 上次应用到切换条/配件面板的状态签名（未变化时不重复写 UI）
var _slot_base_cost: Dictionary = {}  # slot -> 标准 SVD 时该卡的基础价格（800 或免费模式 0）；1P78 版在 800 档时售价 SCOPED_PRICE

# ---- buy-menu kit variant UI / state ----
var _gm: Node = null
var _bm: Control = null
var _panel: Control = null
var _listings: Array = []
var _ui_layer: Control = null
var _arrow_bar: Control = null
var _arrow_l: Button = null
var _arrow_r: Button = null
var _state_lbl: Label = null
var _attach_panel: Control = null
var _attach_title: Label = null
var _attach_body: Label = null
var _ui_slot: int = -1
var _ui_orig: Vector2 = Vector2.ZERO   # 构建 UI 时卡片的 original_position（卡片被缩放/移动后据此重建）
var _ui_scale: float = 1.0            # 构建 UI 时卡片的 scale
var _slot_info: Dictionary = {}        # slot -> {is_sniper, normal, scoped, kit_name, kit_desc, color}
var _slot_scoped: Dictionary = {}      # slot -> bool (current variant state, host-authoritative)
var _external_sig: Dictionary = {}     # slot -> last card signature seen (game-driven load_kit)
var _skip_sig_once: Dictionary = {}    # slot -> true when the next signature change is our own load_kit call

func _ready() -> void:
	_globals = get_node_or_null("/root/Globals")
	_net = get_node_or_null("/root/Network")
	_scope_tpl = _load_glb(SCOPE_PATH)
	_mount_tpl = _load_glb(MOUNT_PATH)
	_eyecup_tpl = _load_glb(EYECUP_PATH)
	if _scope_tpl == null or _mount_tpl == null:
		print("[SpSvd1p78] ERROR: failed to load models, scope=", _scope_tpl != null, " mount=", _mount_tpl != null)
		return
	_load_scope_rig_templates()
	set_process(false)   # 默认休眠：等 SPMod 回调 / 无 SPMod 时由 _activate() 打开
	_spmod_setup()


# SPMod 回调 true 时启用：注册 svds_1p78、开始扫描/挂接瞄具与购买菜单
func _activate() -> void:
	if _mod_active:
		return
	_mod_active = true
	_register_scoped_item()
	print("[SpSvd1p78] v%s 1P78-1 models loaded" % MOD_VERSION)
	set_process(true)
	var tree := get_tree()
	if tree == null:
		return
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	_scan(tree.root)
	# safety net: re-scan a few times shortly after activation (covers nodes added before signals settle)
	for i in 5:
		await tree.create_timer(0.5).timeout
		if not is_inside_tree() or not _mod_active:
			return
		_scan(tree.root)


# SPMod 回调 false 时休眠：撤销注册与 UI，恢复成「没有装」的状态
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
			(ol as Dictionary).erase(SCOPED_ID)
	_reset_buy_menu_state()
	for rig in _rigs:
		var w = rig.get("weapon")
		if w != null and is_instance_valid(w):
			if w.has_meta("sp_1p78_orig_recoil"):
				w.set("recoil", float(w.get_meta("sp_1p78_orig_recoil")))
			if w.has_meta("sp_1p78_orig_spread"):
				w.set("bullet_spread", float(w.get_meta("sp_1p78_orig_spread")))
			if w.has_meta("sp_1p78_orig_grip"):
				w.set("grip_strength", float(w.get_meta("sp_1p78_orig_grip")))
			if w.has_meta("sp_1p78_attached"):
				w.remove_meta("sp_1p78_attached")
		var sv = rig.get("sv")
		if sv != null and is_instance_valid(sv):
			var holder = (sv as Node).get_parent()
			if holder != null and is_instance_valid(holder):
				holder.queue_free()
	_rigs.clear()
	print("[SpSvd1p78] deactivated (dormant)")

# Register the new scoped SVD item: a packed copy of the vanilla weapon_svds.tscn with its own id / name / description
# (and its own inventory icon resolved by Globals.get_item_inventory_icon -> icon_svds_1p78_*.png).
func _register_scoped_item() -> void:
	var g := get_node_or_null("/root/Globals")
	if g == null:
		print("[SpSvd1p78] ERROR: Globals autoload missing")
		return
	var obj_list = g.get("object_list")
	if obj_list == null or not (obj_list is Dictionary):
		return
	if (obj_list as Dictionary).has(SCOPED_ID):
		return
	var base = load("res://objects/items/weapons/weapon_svds.tscn")
	if base == null:
		print("[SpSvd1p78] ERROR: base SVD scene missing")
		return
	var inst = base.instantiate()
	if inst == null:
		return
	inst.set("id", SCOPED_ID)
	inst.set("inventory_name", SCOPED_INVENTORY_NAME)
	inst.set("description", SCOPED_DESC)
	inst.set("extra_description", "")
	var ps := PackedScene.new()
	var err: int = ps.pack(inst)
	inst.free()
	if err != OK:
		print("[SpSvd1p78] ERROR: failed to pack scoped SVD scene err=", err)
		return
	(obj_list as Dictionary)[SCOPED_ID] = ps
	print("[SpSvd1p78] registered scoped SVD item: ", SCOPED_ID)

func _load_glb(path: String) -> PackedScene:
	# Load the GLB into a PackedScene template and free the scene instance right away: keeping an instantiated
	# scene alive outside the tree makes the game crash on exit (heap corruption, same as the old hunter template).
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		print("[SpSvd1p78] append_from_file failed path=", path, " err=", err)
		return null
	var scn = doc.generate_scene(state)
	if scn == null:
		return null
	var ps := PackedScene.new()
	var perr: int = ps.pack(scn)
	scn.free()
	if perr != OK:
		print("[SpSvd1p78] failed to pack template path=", path, " err=", perr)
		return null
	return ps

func _load_scope_rig_templates() -> void:
	# reticle overlay texture (white lines + alpha) loaded straight from the pck payload
	var img := Image.new()
	if img.load(RETICLE_PATH) == OK:
		_reticle_tex = ImageTexture.create_from_image(img)
	else:
		print("[SpSvd1p78] WARN: reticle texture missing: ", RETICLE_PATH)

func _scan(n: Node) -> void:
	if n == null:
		return
	if n is RigidBody3D:
		_try_consider(n)
	for c in n.get_children():
		_scan(c)

func _on_node_added(node: Node) -> void:
	if node == null or not _mod_active:
		return
	if not (node is Node3D):
		return
	if not _maybe(node):
		return
	# deferred so the rest of the spawned subtree is fully in place
	_try_consider.call_deferred(node)

# Cheap prefilter so we don't traverse the whole tree for every added node.
func _maybe(n: Node) -> bool:
	if n is RigidBody3D:
		return true
	var nm := String(n.name).to_lower()
	if nm.contains("svd") or nm.contains("weapon") or nm.contains("rig"):
		return true
	if n is Node3D:
		var sfp := String((n as Node3D).scene_file_path).to_lower()
		if sfp.contains("svd") or sfp.contains("weapon"):
			return true
	var sc = n.get_script()
	if sc != null and sc is Script:
		var rp := String((sc as Script).resource_path).to_lower()
		if rp.contains("weapon") or rp.contains("item"):
			return true
	return false

# Find the weapon/item root that owns node n (nearest RigidBody3D at or above n, bounded climb).
func _weapon_root(n: Node) -> Node:
	var cur: Node = n
	var climb := 0
	while cur != null and climb < 8:
		if cur is RigidBody3D:
			return cur
		cur = cur.get_parent()
		climb += 1
	return null

func _try_consider(n: Node) -> void:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var root := _weapon_root(n)
	if root == null or not is_instance_valid(root):
		return
	_try_attach(root)

# SVD markers inside the weapon subtree, independent of the root's (possibly renamed) node name.
func _subtree_has_svd_marker(n: Node, depth: int) -> bool:
	if depth > 8:
		return false
	if String(n.name).to_lower().contains("weapon_svds"):
		return true
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null and String(mi.mesh.resource_name).to_lower().contains("weapon_svds"):
			return true
	for c in n.get_children():
		if _subtree_has_svd_marker(c, depth + 1):
			return true
	return false

func _is_svd(root: Node, skel: Skeleton3D) -> bool:
	if root is Node3D:
		var sfp := String((root as Node3D).scene_file_path).to_lower()
		if sfp.contains("weapon_svds"):
			return true
	if skel != null:
		for i in skel.get_bone_count():
			if String(skel.get_bone_name(i)).to_lower().contains("svds"):
				return true
	return _subtree_has_svd_marker(root, 0)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

# The SVD body is skinned: its rendered placement in Skeleton3D space is Rx(+90) * mesh coords
# (skin bind vs bone rest differ), so model-offset placements are converted from weapon-render frame into skeleton space.
func _skel_xf(weapon_frame_pos: Vector3) -> Transform3D:
	var b := Basis(Vector3(1, 0, 0), deg_to_rad(90.0))
	return Transform3D(b, b * weapon_frame_pos)

func _try_attach(weapon: Node) -> void:
	if weapon == null or not is_instance_valid(weapon) or not _mod_active:
		return
	if weapon.has_meta("sp_1p78_attached"):
		return
	if _scope_tpl == null or _mount_tpl == null:
		return
	# only the NEW scoped SVD item gets the 1P78 kit; the vanilla SVD ("svds") stays completely untouched
	if String(weapon.get("id")) != SCOPED_ID:
		return
	var skel := _find_skeleton(weapon)
	if skel == null:
		return
	weapon.set_meta("sp_1p78_attached", true)
	# keep extra_description empty: attachment names are only shown in the buy-menu panel, never on the held-item HUD
	weapon.set("extra_description", "")
	# lighter recoil + tighter accuracy on the SVD (weapon data are plain script variables)
	if weapon.get("recoil") != null:
		var base_recoil := float(weapon.get("recoil"))
		weapon.set_meta("sp_1p78_orig_recoil", base_recoil)
		weapon.set("recoil", base_recoil * RECOIL_SCALE)
	if weapon.get("bullet_spread") != null:
		var base_spread := float(weapon.get("bullet_spread"))
		weapon.set_meta("sp_1p78_orig_spread", base_spread)
		weapon.set("bullet_spread", base_spread * 0.5)
	# 持握稳定（抖枪修复）：grip 降到 42 并加角阻尼
	if weapon.get("grip_strength") != null:
		weapon.set_meta("sp_1p78_orig_grip", float(weapon.get("grip_strength")))
		weapon.set("grip_strength", GRIP_STRENGTH_FIX)
	weapon.set("grip_rotational_damping", GRIP_ROT_DAMP)
	var holder := Node3D.new()
	holder.name = "Sp1p78Attach"
	# uniform scale about PIVOT: point w -> ASSEMBLY_SCALE * w + (1 - ASSEMBLY_SCALE) * PIVOT
	var sb := Basis.IDENTITY.scaled(Vector3(ASSEMBLY_SCALE, ASSEMBLY_SCALE, ASSEMBLY_SCALE))
	holder.transform = Transform3D(sb, (1.0 - ASSEMBLY_SCALE) * PIVOT)
	var scope: Node = _scope_tpl.instantiate()
	scope.name = "Scope1P78"
	holder.add_child(scope)
	if scope is Node3D:
		(scope as Node3D).transform = _skel_xf(SCOPE_POS)
	if _eyecup_tpl != null:
		var eyecup: Node = _eyecup_tpl.instantiate()
		eyecup.name = "Eyecup1P78"
		scope.add_child(eyecup)
		if eyecup is Node3D:
			(eyecup as Node3D).transform = Transform3D(Basis.IDENTITY, EYECUP_POS)
	var mount: Node = _mount_tpl.instantiate()
	mount.name = "Mount1P78"
	holder.add_child(mount)
	if mount is Node3D:
		(mount as Node3D).transform = _skel_xf(MOUNT_POS)
	skel.add_child(holder)
	_attach_scope_view(weapon, skel, holder)
	print("[SpSvd1p78] attached 1P78-1 scope+mount to SVD item ", weapon.name, " at ", weapon.get_path())

# ----------------------------------------------------------------------------------------------------
# Scope view (aim view through the 1P78 tube) - cloned from the game's hunter scope rig
# ----------------------------------------------------------------------------------------------------
func _attach_scope_view(weapon: Node, skel: Skeleton3D, holder: Node3D) -> void:
	var ts := _skel_xf(SCOPE_POS)                      # scope node transform in (pre-scale) skeleton space
	var k: float = QUAD_WIDTH / HUNTER_QUAD_WIDTH
	var lens_c := Vector3(0.0, SCOPE_AXIS_Y, EYEPIECE_Z)
	# zeroing pitch: tilt the whole sight picture down by theta about the scope X axis (scope centre -> bore line at ZERO_DIST)
	var theta: float = atan(SIGHT_ABOVE_BORE / ZERO_DIST)
	var tilt := Basis(Vector3(1, 0, 0), theta)
	# proper rotation (180 deg about Y): local X -> scope -X, so the sight picture is NOT mirrored; plane faces the shooter
	var q_basis := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
	var view_basis := ts.basis * tilt * q_basis
	var quad_pos := ts * lens_c
	# quad size: hunter's decagon is 0.040912 x 0.043018; scaled by k it matches the old rig's quad extents
	var qw: float = 0.040912 * k
	var qh: float = 0.043018 * k

	# ---- build the scope-view rig from scratch (no hunter scene instance: keeping one alive crashes on exit) ----
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var sv := MeshInstance3D.new()
	sv.name = "ScopeView"
	sv.mesh = qm
	sv.transform = Transform3D(view_basis * Basis.from_scale(Vector3(qw, qh, 1.0)), quad_pos)
	sv.visible = false
	holder.add_child(sv)

	var vp := SubViewport.new()
	vp.name = "SubViewport"
	vp.size = Vector2i(256, 256)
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

	# dark backing quad right behind the viewport texture (shows as the dark lens face when not aiming)
	var sb := MeshInstance3D.new()
	sb.name = "ScopeBack"
	sb.mesh = qm
	sb.transform = Transform3D(view_basis * Basis.from_scale(Vector3(qw, qh, 1.0)), quad_pos + tilt * Vector3(0.0, 0.0, 0.0006))
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.1553, 0.1552, 0.16, 1.0)
	bmat.roughness = 0.15
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sb.material_override = bmat
	holder.add_child(sb)

	# move the aim camera (zoom_point) onto the scope: behind the eyecup, on the scope axis
	var zp: Node3D = weapon.get_node_or_null("zoom_point")
	if zp == null:
		zp = Marker3D.new()
		zp.name = "zoom_point"
		weapon.add_child(zp)
	var eye_unscaled: Vector3 = ts * Vector3(lens_c.x, lens_c.y, EYEPIECE_Z - EYE_BACK)
	var eye_final: Vector3 = eye_unscaled * ASSEMBLY_SCALE + PIVOT * (1.0 - ASSEMBLY_SCALE)
	var to_root: Transform3D = weapon.global_transform.affine_inverse() * skel.global_transform
	zp.position = to_root * eye_final
	zp.rotation = Vector3.ZERO
	weapon.set("zoom_point", zp)
	weapon.set("zoom_fov", SCOPE_ZOOM_FOV)
	# sub-viewport camera sits SCOPE_VIEW_FORWARD ahead of the eyepiece along the scope axis (holder space, pre-ASSEMBLY_SCALE);
	# store its transform relative to the weapon root so _process can place it each frame
	var holder_xf: Transform3D = weapon.global_transform.affine_inverse() * holder.global_transform
	var cam_local: Transform3D = holder_xf * Transform3D(view_basis, quad_pos + view_basis * Vector3(0.0, 0.0, -SCOPE_VIEW_FORWARD))
	_rigs.append({"weapon": weapon, "sv": sv, "sb": sb, "vp": vp, "cam": cam, "cam_local": cam_local, "attr_src": null, "shown": false})

# Keep the scope camera lit like the player's camera: copy its environment and (auto-exposure) attributes, then
# layer the near-field depth of field on top.
func _process(_delta: float) -> void:
	if not _mod_active:
		return
	# scope-view rig: only shown/rendered while the local player holds the scoped weapon; camera follows the gun,
	# environment/auto-exposure attributes are copied from the player camera
	if not _rigs.is_empty():
		var dead: Array = []
		for rig in _rigs:
			var w = rig.weapon
			var sv = rig.sv
			var vp: SubViewport = rig.vp
			var cam: Camera3D = rig.cam
			if not is_instance_valid(w) or not is_instance_valid(sv) or vp == null or cam == null:
				dead.append(rig)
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
			cam.global_transform = (w as Node3D).global_transform * (rig.cam_local as Transform3D)
			var vp_owner: Viewport = (sv as Node).get_viewport()
			if vp_owner == null:
				continue
			var pc: Camera3D = vp_owner.get_camera_3d()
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
		for r in dead:
			_rigs.erase(r)
	_poll_buy_menu()

# ====================================================================================================
# Buy-menu SVD kit variant: left/right arrows above the SVD card + attachments panel below the card.
# Police only. Host-authoritative: the host swaps its police loadout for the sniper slot between the
# normal SVD and the scoped SVD item, then broadcasts the state to every peer.
# ====================================================================================================
func _poll_buy_menu() -> void:
	if _globals == null or not is_instance_valid(_globals):
		_globals = get_node_or_null("/root/Globals")
		if _globals == null:
			return
	var gm = _globals.get("gamemode")
	if gm == null or not is_instance_valid(gm):
		_reset_buy_menu_state()
		return
	if gm != _gm:
		_gm = gm
		_bm = null
		_panel = null
		_listings.clear()
		_slot_info.clear()
		_slot_scoped.clear()
		_slot_base_cost.clear()
		_external_sig.clear()
		_skip_sig_once.clear()
		_ui_slot = -1
		_rebuild_ui()
	if _bm == null or not is_instance_valid(_bm):
		_bm = gm.get_node_or_null("interface/buy_menu")
		if _bm == null:
			return
	if _panel == null or not is_instance_valid(_panel):
		_panel = _bm.get_node_or_null("kit_selection_panel")
		_listings.clear()
		if _panel != null:
			for nm in KIT_LISTING_NAMES:
				_listings.append(_panel.get_node_or_null(nm))
	if _panel == null:
		return
	# 购买界面没打开时跳过卡片签名扫描（每帧 4 张卡片的字符串拼接是空闲时最大的浪费）
	if not _panel.is_visible_in_tree():
		return
	var sniper_slot := -1
	for i in _listings.size():
		var l = _listings[i]
		if l == null or not is_instance_valid(l):
			continue
		var sig := _card_sig(l)
		if sig == "":
			continue
		if not _external_sig.has(i) or String(_external_sig[i]) != sig:
			_external_sig[i] = sig
			if bool(_skip_sig_once.get(i, false)):
				_skip_sig_once[i] = false
			else:
				_on_card_loaded(i, l)
		var info: Dictionary = _slot_info.get(i, {})
		if bool(info.get("is_sniper", false)) and _is_svd_card(l):
			sniper_slot = i
	if sniper_slot != _ui_slot:
		_ui_slot = sniper_slot
		_rebuild_ui()
	if _ui_slot >= 0:
		# 卡片被商店布局缩放/移动（SpKs23 统一缩卡）时重建 UI 以跟随新位置与宽度
		var lu = _listings[_ui_slot] if _ui_slot < _listings.size() else null
		if lu != null and is_instance_valid(lu):
			var o = lu.get("original_position")
			var sc := 1.0
			if lu is Control:
				sc = (lu as Control).scale.x
			if (o != null and o is Vector2 and not (o as Vector2).is_equal_approx(_ui_orig)) or absf(sc - _ui_scale) > 0.001:
				_rebuild_ui()
		_update_variant_ui()

func _reset_buy_menu_state() -> void:
	if _gm == null and _panel == null and _ui_slot == -1:
		return
	_gm = null
	_bm = null
	_panel = null
	_listings.clear()
	_slot_info.clear()
	_slot_scoped.clear()
	_slot_base_cost.clear()
	_external_sig.clear()
	_skip_sig_once.clear()
	_ui_slot = -1
	_rebuild_ui()

func _card_sig(l) -> String:
	if l == null or not is_instance_valid(l):
		return ""
	var ptex := ""
	var pcont = l.get("primary_item_container")
	if pcont != null and is_instance_valid(pcont):
		for c in pcont.get_children():
			if c is TextureRect and not c.is_queued_for_deletion() and (c as TextureRect).texture != null and is_instance_valid(c):
				ptex = (c as TextureRect).texture.resource_path
				break
	var pl = l.get("primary_item_label")
	var ptext := ""
	if pl != null and is_instance_valid(pl):
		ptext = (pl as Label).text
	return String(l.get("loaded_kit_name")) + "|" + ptext + "|" + ptex + "|" + String(l.get("loaded_kit_desc"))

func _is_svd_card(l) -> bool:
	var pcont = l.get("primary_item_container")
	if pcont != null and is_instance_valid(pcont):
		for c in pcont.get_children():
			if c is TextureRect and not c.is_queued_for_deletion() and (c as TextureRect).texture != null and is_instance_valid(c):
				var rp: String = (c as TextureRect).texture.resource_path
				if rp.contains("icon_svds"):
					return true
				break
	var pl = l.get("primary_item_label")
	if pl != null and is_instance_valid(pl):
		var t: String = (pl as Label).text
		if t.begins_with("SVD"):
			return true
	return false

func _id_from_icon_path(p: String) -> String:
	var b := p.get_file()
	if not b.begins_with("icon_"):
		return ""
	var s := b.substr(5)
	if s.ends_with(".png"):
		s = s.substr(0, s.length() - 4)
	var us := s.rfind("_")
	if us <= 0:
		return ""
	return s.substr(0, us)

func _first_texture_id(container) -> String:
	if container == null or not is_instance_valid(container):
		return ""
	for c in container.get_children():
		if c is TextureRect and not c.is_queued_for_deletion() and (c as TextureRect).texture != null and is_instance_valid(c):
			return _id_from_icon_path((c as TextureRect).texture.resource_path)
	return ""

func _label_mag_count(t: String) -> int:
	var k := t.find(" - x")
	if k < 0:
		return 0
	var i := k + 4
	var n := 0
	while i < t.length() and t[i] >= "0" and t[i] <= "9":
		n = n * 10 + int(t[i])
		i += 1
	return n

func _first_mag_id(item_id: String) -> String:
	if item_id == "":
		return ""
	var g := get_node_or_null("/root/Globals")
	if g == null:
		return ""
	var ps = g.call("get_object", item_id)
	if ps == null:
		return ""
	var it = ps.instantiate()
	if it == null:
		return ""
	var mid := ""
	var vm = it.get("valid_magazine_ids")
	if vm != null and vm is Array and (vm as Array).size() > 0:
		mid = String(vm[0])
	it.free()
	return mid

func _on_card_loaded(slot: int, l) -> void:
	_slot_scoped[slot] = false
	var info := _parse_listing(l)
	_slot_info[slot] = info
	var scoped_now := bool(info.get("scoped", false))
	_slot_scoped[slot] = scoped_now
	# 价格维护：1P78 状态保留基础价 800；非 1P78 状态若上一回合残留 1000 则恢复为基础价
	# （v0.2.1：PKM 卡片售价同为 1000P，由 SpPkm 维护，这里识别到 PKM 卡片时只记基础价、不动它的 1000P；
	#  v0.2.2：1.0.7 警方 800 档新增原版 RPK 卡片（id rpk），非狙击手卡，走下面的通用复位分支恢复 800P）
	var raw_cost := int(l.get("cost")) if (l != null and l.get("cost") != null) else 0
	if scoped_now:
		if raw_cost == SCOPED_PRICE:
			_slot_base_cost[slot] = 800
		elif not _slot_base_cost.has(slot):
			_slot_base_cost[slot] = raw_cost
		_apply_variant_price(slot, true)
	else:
		var prim := ""
		var nrm = info.get("normal", null)
		if nrm is Dictionary and (nrm as Dictionary).has(0) and (nrm as Dictionary)[0] is Array and ((nrm as Dictionary)[0] as Array).size() > 0:
			prim = String(((nrm as Dictionary)[0] as Array)[0])
		if prim == "pkm":
			_slot_base_cost[slot] = _default_base_price()
		else:
			if raw_cost == SCOPED_PRICE:
				raw_cost = int(_slot_base_cost.get(slot, _default_base_price()))
				_set_listing_cost(l, raw_cost)
			_slot_base_cost[slot] = raw_cost
	if bool(info.get("is_sniper", false)):
		print("[SpSvd1p78] buy menu: SVD kit detected in slot ", slot, " (", String(info.get("kit_name", "")), ")")

func _parse_listing(l) -> Dictionary:
	var info := {}
	var pl = l.get("primary_item_label")
	var sl = l.get("secondary_item_label")
	var p_id := _first_texture_id(l.get("primary_item_container"))
	var s_id := _first_texture_id(l.get("secondary_item_container"))
	var p_mags := _label_mag_count((pl as Label).text) if (pl != null and is_instance_valid(pl)) else 0
	var s_mags := _label_mag_count((sl as Label).text) if (sl != null and is_instance_valid(sl)) else 0
	var p_mag_id := _first_mag_id(p_id)
	var s_mag_id := _first_mag_id(s_id)
	var others: Array = []
	var ocont = l.get("other_container")
	if ocont != null and is_instance_valid(ocont):
		for c in ocont.get_children():
			if c is TextureRect and not c.is_queued_for_deletion() and (c as TextureRect).texture != null and is_instance_valid(c):
				var oid := _id_from_icon_path((c as TextureRect).texture.resource_path)
				if oid != "":
					others.append(oid)
	var normal := {}
	normal[0] = [p_id, s_id]
	normal[1] = []
	for k in p_mags:
		normal[1].append(p_mag_id)
	normal[2] = []
	for k in s_mags:
		normal[2].append(s_mag_id)
	normal[3] = others
	var scoped_now := (p_id == SCOPED_ID)
	var is_sniper := (p_id == "svds" or scoped_now)
	var scoped: Dictionary = normal.duplicate(true)
	if is_sniper:
		# 标准状态的主武器固定为原版 svds（从 1P78 状态刷新来时 normal 也要是标准 SVD）
		normal[0][0] = "svds"
		scoped[0][0] = SCOPED_ID
	var col := Color.WHITE
	var banner = l.get("desc_banner")
	if banner != null and is_instance_valid(banner):
		col = (banner as ColorRect).color
	info["is_sniper"] = is_sniper
	info["scoped"] = scoped_now
	info["normal"] = normal
	info["scoped_loadout"] = scoped
	info["kit_name"] = String(l.get("loaded_kit_name")).replace(" · 1P78", "")
	info["kit_desc"] = String(l.get("loaded_kit_desc"))
	info["color"] = col
	return info

# ---- UI ----
func _rebuild_ui() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		var old_layer: Node = _ui_layer
		# 先摘下再释放：旧箭头立即离开场景树，不会在释放过程中触发 hover 回调
		if old_layer.get_parent() != null:
			old_layer.get_parent().remove_child(old_layer)
		old_layer.queue_free()
	_ui_layer = null
	_arrow_bar = null
	_arrow_l = null
	_arrow_r = null
	_state_lbl = null
	_attach_panel = null
	_attach_title = null
	_attach_body = null
	_ui_key = ""
	_ui_orig = Vector2.ZERO
	_ui_scale = 1.0
	if _ui_slot < 0 or _panel == null or not is_instance_valid(_panel):
		return
	if _ui_slot >= _listings.size():
		return
	var l = _listings[_ui_slot]
	if l == null or not is_instance_valid(l):
		return
	var info: Dictionary = _slot_info.get(_ui_slot, {})
	if not bool(info.get("is_sniper", false)):
		return
	var orig: Vector2 = l.get("original_position")
	var card_scale := 1.0
	if l is Control:
		card_scale = (l as Control).scale.x
	var card_w: float = 232.0 * card_scale
	var x := orig.x
	var y := orig.y
	var col: Color = info.get("color", Color.WHITE)
	var layer := Control.new()
	layer.name = "Sp1p78VariantUI"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.position = Vector2.ZERO
	layer.size = _panel.size
	_panel.add_child(layer)
	_ui_layer = layer

	# ---- arrow bar right above the SVD card ----
	var bar := ColorRect.new()
	bar.name = "ArrowBar"
	bar.color = Color(0.04, 0.04, 0.045, 0.86)
	var arrow_sz := Vector2(34.0, 28.0)
	bar.position = Vector2(x, y - 46.0)
	bar.size = Vector2(card_w, 38.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	_arrow_bar = bar
	_arrow_l = _make_arrow_button(-1, Vector2(4.0, 5.0), arrow_sz)
	_arrow_r = _make_arrow_button(1, Vector2(card_w - 38.0, 5.0), arrow_sz)
	bar.add_child(_arrow_l)
	bar.add_child(_arrow_r)
	_arrow_l.pressed.connect(_on_arrow_pressed.bind(-1))
	_arrow_r.pressed.connect(_on_arrow_pressed.bind(1))
	_state_lbl = Label.new()
	_state_lbl.name = "VariantLabel"
	_state_lbl.position = Vector2(40.0, 4.0)
	_state_lbl.size = Vector2(card_w - 80.0, 30.0)
	_state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_lbl.add_theme_font_size_override("font_size", 15)
	bar.add_child(_state_lbl)

	# ---- attachments panel below the card (inside the description area, under the game's back/continue buttons) ----
	var ap := ColorRect.new()
	ap.name = "AttachmentsPanel"
	ap.color = Color(0.04, 0.04, 0.045, 0.78)
	ap.position = Vector2(x, y + 368.0 * card_scale + 8.0)
	ap.size = Vector2(card_w, 140.0)
	ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ap)
	_attach_panel = ap
	var accent := ColorRect.new()
	accent.color = col
	accent.position = Vector2(0.0, 0.0)
	accent.size = Vector2(card_w, 4.0)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(accent)
	_attach_title = Label.new()
	_attach_title.position = Vector2(10.0, 8.0)
	_attach_title.size = Vector2(card_w - 20.0, 24.0)
	_attach_title.add_theme_font_size_override("font_size", 16)
	_attach_title.modulate = col.lightened(0.35)
	ap.add_child(_attach_title)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.14)
	sep.position = Vector2(10.0, 34.0)
	sep.size = Vector2(card_w - 20.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ap.add_child(sep)
	_attach_body = Label.new()
	_attach_body.position = Vector2(10.0, 40.0)
	_attach_body.size = Vector2(card_w - 20.0, 94.0)
	_attach_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attach_body.add_theme_font_size_override("font_size", 13)
	ap.add_child(_attach_body)
	_ui_orig = orig
	_ui_scale = card_scale
	_refresh_ui_texts()

func _make_arrow_button(dir: int, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.name = "ArrowLeft" if dir < 0 else "ArrowRight"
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
	var glyph := ArrowGlyph.new()
	glyph.dir = dir
	glyph.position = Vector2.ZERO
	glyph.size = sz
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(glyph)
	# 直接连到 glyph 的方法（不使用捕获 glyph 的 lambda），glyph 释放时连接自动断开，避免崩溃
	b.mouse_entered.connect(glyph.set_hover.bind(true))
	b.mouse_exited.connect(glyph.set_hover.bind(false))
	return b

func _local_team() -> int:
	if _gm == null or not is_instance_valid(_gm):
		return -1
	if _net == null or not is_instance_valid(_net):
		_net = get_node_or_null("/root/Network")
		if _net == null:
			return -1
	var sid = _net.get("steam_id")
	var t = _gm.call("get_player_stat", int(sid), "team")
	return int(t) if t != null else -1

func _is_free_mode() -> bool:
	var k := _gm_kind()
	return k == "gamemode_tdm" or k == "gamemode_arena" or k == "gamemode_practice"


func _gm_kind() -> String:
	if _gm == null or not is_instance_valid(_gm) or _gm.get_script() == null:
		return ""
	return String((_gm.get_script() as Script).resource_path).get_file().get_basename()


# 人质模式：仅警方可切 1P78 变体；团队死斗 / 人质练习 / 竞技场：任意阵营（真人）的 SVD 卡片都可切
func _team_can_toggle() -> bool:
	var t := _local_team()
	if _is_free_mode():
		return t == 1 or t == TEAM_POLICE
	return t == TEAM_POLICE


func _update_variant_ui() -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		return
	var show_ui := _team_can_toggle()
	if _ui_layer.visible != show_ui:
		_ui_layer.visible = show_ui
	if not show_ui:
		return
	var l = _listings[_ui_slot] if _ui_slot < _listings.size() else null
	var enabled := false
	if l != null and is_instance_valid(l):
		var e = l.get("enabled")
		enabled = bool(e) if e != null else false
	var scoped := bool(_slot_scoped.get(_ui_slot, false))
	# 状态没变就不重复写按钮 / 文本（避免每帧触发 Label 重排与重绘）
	var key := "%s|%s|%s" % [str(enabled), str(scoped), str(_ui_slot)]
	if key == _ui_key:
		return
	_ui_key = key
	for b in [_arrow_l, _arrow_r]:
		if b != null and is_instance_valid(b):
			(b as Button).disabled = not enabled
			(b as Button).modulate.a = 1.0 if enabled else 0.45
	_refresh_ui_texts()

func _refresh_ui_texts() -> void:
	if _state_lbl == null or not is_instance_valid(_state_lbl):
		return
	var info: Dictionary = _slot_info.get(_ui_slot, {})
	var scoped := bool(_slot_scoped.get(_ui_slot, false))
	if scoped:
		_state_lbl.text = "1P78 瞄具版"
		_state_lbl.modulate = Color(1.0, 0.86, 0.45, 1.0)
	else:
		_state_lbl.text = "标准 SVD"
		_state_lbl.modulate = Color(0.9, 0.9, 0.92, 1.0)
	if _attach_title != null and is_instance_valid(_attach_title):
		_attach_title.text = "配件"
	if _attach_body != null and is_instance_valid(_attach_body):
		if scoped:
			var lines := PackedStringArray()
			for a in VARIANT_ATTACHMENTS:
				lines.append("· " + String(a))
			_attach_body.text = "\n".join(lines)
			_attach_body.modulate = Color(1, 1, 1, 0.96)
		else:
			_attach_body.text = "· 无配件\n  （原厂机械瞄具）"
			_attach_body.modulate = Color(1, 1, 1, 0.62)

func _on_arrow_pressed(dir: int) -> void:
	if _ui_slot < 0 or _ui_slot >= _listings.size():
		return
	if not _team_can_toggle():
		return
	var l = _listings[_ui_slot]
	if l == null or not is_instance_valid(l):
		return
	var e = l.get("enabled")
	if e == null or not bool(e):
		return
	var want := (dir > 0)
	if want == bool(_slot_scoped.get(_ui_slot, false)):
		return
	var net := get_node_or_null("/root/Network")
	if net == null:
		return
	# always route through the host so the host's loadout table and every peer stay in sync
	net.call("send", 1, self, "RPC_sp1p78_set_variant", [_ui_slot, want])

func _listing_node(slot: int):
	if _gm == null or not is_instance_valid(_gm):
		return null
	var l = _gm.get("kit_listing_" + str(slot + 1))
	if l != null and is_instance_valid(l):
		return l
	return null


func _card_meta(slot: int, scoped: bool) -> Dictionary:
	var info: Dictionary = _slot_info.get(slot, {})
	var nm := String(info.get("kit_name", ""))
	var ds := String(info.get("kit_desc", ""))
	var col: Color = info.get("color", Color.WHITE)
	var l = _listing_node(slot)
	if nm == "" and l != null:
		nm = String(l.get("loaded_kit_name"))
		ds = String(l.get("loaded_kit_desc"))
		var banner = l.get("desc_banner")
		if banner != null and is_instance_valid(banner):
			col = (banner as ColorRect).color
	if scoped:
		nm = nm + " · 1P78"
	return {"name": nm, "desc": ds, "color": col}


func _apply_variant_card(slot: int, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var l = _listing_node(slot)
	if l == null:
		return
	_skip_sig_once[slot] = true
	l.call("load_kit", loadout, kit_name, kit_desc, kit_color)
	# 带 1P78 瞄具版价格 1000P；标准 SVD 保持基础价
	_apply_variant_price(slot, bool(_slot_scoped.get(slot, false)))


func _default_base_price() -> int:
	# 免费模式（tdm / 练习 / 竞技场）卡价为 0；人质模式 800 档为 800
	return 0 if _is_free_mode() else 800


func _slot_base(slot: int) -> int:
	if _slot_base_cost.has(slot):
		return int(_slot_base_cost[slot])
	return _default_base_price()


## 设置卡片价格与显示文本（kit_listing 的 cost 变量 + price_label；原版 RPC_select_kit 用 cost 扣费）
func _set_listing_cost(l, price: int) -> void:
	if l == null or not is_instance_valid(l):
		return
	l.set("cost", price)
	var pl = l.get("price_label")
	if pl == null or not is_instance_valid(pl):
		pl = l.get_node_or_null("bg/price_banner/price_label")
	if pl != null and is_instance_valid(pl) and pl is Label:
		if price == 0:
			# 原版显示 "FREE"，SPMod 汉化后显示 "免费"：沿用卡片当前文案，不把 "免费" 改成 "FREE"
			(pl as Label).text = "免费" if (pl as Label).text == "免费" else "FREE"
		else:
			(pl as Label).text = "%sP" % price


func _apply_variant_price(slot: int, scoped: bool) -> void:
	var l = _listing_node(slot)
	if l == null:
		return
	var base := _slot_base(slot)
	var price := (SCOPED_PRICE if (scoped and base == 800) else base)
	_set_listing_cost(l, price)


func RPC_sp1p78_set_variant(remote_id: int, slot: int, scoped: bool) -> void:
	# host only: a player asks to switch an SVD card between standard SVD and the 1P78 scoped variant
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
	if net == null or not bool(net.get("is_host")):
		return
	var g := _globals
	if g == null or not is_instance_valid(g):
		g = get_node_or_null("/root/Globals")
	if g == null:
		return
	var gm = g.get("gamemode")
	if gm == null or not is_instance_valid(gm) or gm != _gm:
		return
	var team := int(gm.call("get_player_stat", remote_id, "team"))
	if team != TEAM_POLICE and not (_is_free_mode() and team == 1):
		return
	var los = gm.get("loadouts")
	if los == null or not (los is Dictionary):
		return
	var pair = (los as Dictionary).get(slot)
	if not (pair is Array) or (pair as Array).size() < 2:
		return
	var idx: int = team - 1
	var cur = (pair as Array)[idx]
	if not (cur is Dictionary):
		return
	# 原地改主武器 id（不换 loadout 字典引用）：PSG-1 / PKM 的刷新检测按引用比较，不会把变体切换当成新回合刷新
	var lo: Dictionary = cur
	if not lo.has(0) or not (lo[0] is Array) or (lo[0] as Array).size() < 1:
		return
	var prim := String((lo[0] as Array)[0])
	if scoped:
		if prim != "svds":
			return
		(lo[0] as Array)[0] = SCOPED_ID
	else:
		if prim != SCOPED_ID:
			return
		(lo[0] as Array)[0] = "svds"
	if _gm_kind() == "gamemode_arena":
		(pair as Array)[0] = lo
		(pair as Array)[1] = lo
	(los as Dictionary)[slot] = pair
	_slot_scoped[slot] = scoped
	# 价格：无论主机本地是哪个阵营都要把该卡 cost 更新（主机的 RPC_select_kit 按它扣费）；
	# 若主机本地不是该阵营，则不改主机自己（另一阵营）卡片上显示的价格文本
	var lprice = _listing_node(slot)
	if lprice != null:
		var base_p := _slot_base(slot)
		var price := (SCOPED_PRICE if (scoped and base_p == 800) else base_p)
		if _local_team() == team:
			_set_listing_cost(lprice, price)
		else:
			lprice.set("cost", price)
	var meta := _card_meta(slot, scoped)
	if _local_team() == team:
		_apply_variant_card(slot, lo, String(meta.name), String(meta.desc), meta.color)
		if slot == _ui_slot:
			_refresh_ui_texts()
	net.call("send", -1, self, "RPC_sp1p78_variant_state", [slot, team, scoped, lo, meta.name, meta.desc, meta.color])


func RPC_sp1p78_variant_state(remote_id: int, slot: int, team: int, scoped: bool, loadout: Dictionary, kit_name: String, kit_desc: String, kit_color: Color) -> void:
	var net := _net
	if net == null or not is_instance_valid(net):
		net = get_node_or_null("/root/Network")
	if net == null:
		return
	if remote_id != int(net.get("steam_id")) and not bool(net.call("is_member_host", remote_id)):
		return
	if _local_team() != team:
		return
	_slot_scoped[slot] = scoped
	_apply_variant_card(slot, loadout, kit_name, kit_desc, kit_color)
	if slot == _ui_slot:
		_refresh_ui_texts()


class ArrowGlyph extends Control:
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
