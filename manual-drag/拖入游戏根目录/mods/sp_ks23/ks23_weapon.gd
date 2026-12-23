extends "res://objects/items/weapons/weapon_single_action.gd"
## KS-23 泵动霰弹枪的运行时武器脚本（挂在 mods/sp_ks23 注册的 ks23 物品场景上）。
##
## 在克隆的原版 weapon_single_action.gd 基础上：
##   1. 记录弹仓里每一发已装填弹药的种类（按装填顺序 FIFO），开火时按当前弹种切换武器参数：
##        · 默认弹（黄色 23mm 弹壳，magazine_ks23）          ：原版霰弹 10 弹丸 / 单弹丸倍率 4.0 / 初速 90 / 散布 2.0°
##                                                              弹丸超过 8m 后伤害快速衰减（见 ks23_bullet.gd）
##        · 低致命弹（灰色弹壳，magazine_ks23_gray）          ：套用原版 OSA 弹药（TRAUMATIC 弹种、初速 80、8 弹丸、
##                                                              muzzle_flash_osa / debris_osa_casing），单弹丸倍率仅 0.08：
##                                                              几乎不造成失血/骨伤，只触发原版 TRAUMA 的脑震荡/意识下降（晕眩），
##                                                              且命中后把 host 端 consciousness 下限锁在 0.35（不会倒地/致死，见 ks23_bullet.gd）
##        · 闪光弹（橙色弹壳，magazine_ks23_flash）           ：不发射弹丸，套用原版 FLASH GRENADE 的闪光爆炸特效与致盲逻辑，
##                                                              范围为枪口正前方 135° 锥形（半角 67.5°）、18m，闪光 5s；
##                                                              戴防毒面具的目标闪 2s；锥形外（其余角度）不闪。
##   2. 闪光弹的具体致盲由 SpKs23（autoload）在受害者本机驱动 human.flash 实现。

const AMMO_BUCK := 0
const AMMO_TRAUMA := 1
const AMMO_FLASH := 2

const MAG_ID_BUCK := "magazine_ks23"
const MAG_ID_TRAUMA := "magazine_ks23_gray"
const MAG_ID_FLASH := "magazine_ks23_flash"

## 弹种参数表（type 使用 Bullet.TYPE 的整数值：PELLET=5、TRAUMATIC=10）
const AMMO_TABLE := {
	AMMO_BUCK: {"type": 5, "velocity": 90.0, "pellets": 10, "dmg": 4.0, "spread": 2.0, "flash": "muzzle_flash_izh", "casing": ""},
	AMMO_TRAUMA: {"type": 10, "velocity": 80.0, "pellets": 8, "dmg": 0.08, "spread": 2.0, "flash": "muzzle_flash_osa", "casing": "debris_osa_casing"},
	AMMO_FLASH: {"type": 5, "velocity": 90.0, "pellets": 0, "dmg": 0.0, "spread": 2.0, "flash": "muzzle_flash_izh", "casing": ""},
}

## ---- 闪光弹参数（对照原版 FLASH GRENADE：flash_explosion 特效 + flash_area 致盲） ----
## 开火瞬间直接在枪口位置触发原版 flash_explosion 特效/音效（所有端都能看到，无论是否在致盲范围）；
## 致盲只判定位置：枪口正前方 135° 锥形内、18m 内、视线未被遮挡的人类闪光 5s；
## 其中戴防毒面具的目标闪光时间降为 2s（不再完全免疫）；锥形之外（其余角度）不闪，只能看到枪口的闪光爆炸特效。
## 原版致盲量 human.flash 由 human.gd 的 vitality_tick_timer 每 0.4s 减 0.06（0.15/s），
## HUD 再按 flash_gradient 把它转成白屏透明度（≥0.7 为纯白）。因此 strength = 闪光时间 × 0.15。
const FLASH_EXPLOSION_EFFECT := "flash_explosion"
const FLASH_CONE_HALF_DEG := 67.5      # 枪口正前方 135° 锥形（半角 67.5°）
const FLASH_MAX_DIST := 18.0           # 原版 FLASH GRENADE 的 explosion_radius = 18m
const FLASH_DECAY_RATE := 0.15         # human.flash 每秒自然衰减量（0.06 / 0.4s）
const FLASH_FULL_TIME := 5.0           # 锥内目标：闪光 5s（写入 flash=0.75，白屏起始纯白后渐退）
const FLASH_GASMASK_TIME := 2.0        # 戴防毒面具的目标：闪光 2s（写入 flash=0.30）

var _shell_queue: Array = []   # 弹仓内已装填弹种（FIFO，与装填顺序一致）
var _shot_ammo: int = AMMO_BUCK


func _ammo_from_mag_id(mag_id: String) -> int:
	if mag_id == MAG_ID_TRAUMA:
		return AMMO_TRAUMA
	if mag_id == MAG_ID_FLASH:
		return AMMO_FLASH
	return AMMO_BUCK


func _apply_ammo(ammo: int) -> void:
	var d: Dictionary = AMMO_TABLE.get(ammo, AMMO_TABLE[AMMO_BUCK])
	set("bullet_type", int(d["type"]))
	bullet_velocity = float(d["velocity"])
	bullets_per_shot = int(d["pellets"])
	bullet_damage_multiplier = float(d["dmg"])
	bullet_spread = float(d["spread"])
	final_accuracy = deg_to_rad(bullet_spread)
	muzzle_flash_effect = String(d["flash"])
	bullet_casing_effect_override = String(d["casing"])


## 装填：原版逻辑把弹药盒里的 1 发转移到弹仓（bullets_left += 1），这里额外记下这一发的弹种
func RPC_load_ammo(remote_id: int, magazine_path: String):
	var magazine = get_node_or_null(magazine_path)
	var t := AMMO_BUCK
	if magazine != null and magazine.get("id") != null:
		t = _ammo_from_mag_id(String(magazine.get("id")))
	super.RPC_load_ammo(remote_id, magazine_path)
	if magazine != null and is_instance_valid(magazine):
		_shell_queue.append(t)


## 开火序列：先取出本发弹种并切换武器参数，再走原版流程（抛壳特效读 bullet_casing_effect_override，shoot_round 走下方重写）
func RPC_primary_action_sequence(remote_id: int, spawn_casing: bool, is_empty: bool):
	if is_empty:
		super.RPC_primary_action_sequence(remote_id, spawn_casing, is_empty)
		return
	_take_next_ammo()
	super.RPC_primary_action_sequence(remote_id, spawn_casing, is_empty)


## 取出弹仓里的下一发弹种并写入本发武器参数（FIFO；队列为空时回退默认弹）
func _take_next_ammo() -> int:
	var t := AMMO_BUCK
	if not _shell_queue.is_empty():
		t = int(_shell_queue.pop_front())
	_shot_ammo = t
	_apply_ammo(t)
	return t


func _hide_muzzle_light() -> void:
	if is_instance_valid(muzzle_light):
		muzzle_light.visible = false


func shoot_round():
	if !is_instance_valid(anchor_master):
		return

	Globals.spawn_local_effect(muzzle_flash_effect, muzzle_point.global_position, muzzle_point.global_transform.basis.y)
	if muzzle_light_tween:
		if muzzle_light_tween.is_running():
			muzzle_light_tween.stop()
	muzzle_light_tween = create_tween().set_ease(Tween.EASE_IN)
	muzzle_light.visible = true
	muzzle_light.light_energy = 1.0
	muzzle_light_tween.tween_property(muzzle_light, "light_energy", 0.0, 0.07)
	muzzle_light_tween.tween_callback(_hide_muzzle_light)

	var human: Human = anchor_master.human
	if !human:
		return

	bullets_left -= 1

	if _shot_ammo == AMMO_FLASH:
		# 闪光弹：不发射弹丸；在枪口正前方 135° 锥形范围触发原版闪光爆炸与致盲
		if Network.is_authority(self):
			var origin: Vector3 = muzzle_point.global_position
			var fwd: Vector3 = muzzle_point.global_transform.basis.y.normalized()
			var shooter_path: String = human.get_path()
			Network.send(0, self, "RPC_sp_ks23_flash", [origin, fwd, shooter_path])
	else:
		# 实弹：与 weapon.gd 原版 shoot_round 相同的散布 / 弹丸生成逻辑，参数由当前弹种写入
		for i in bullets_per_shot:
			shooter.rotation.x = original_shooter_rotation.x + randf_range(-final_accuracy, final_accuracy)
			shooter.rotation.y = original_shooter_rotation.y + randf_range(-final_accuracy, final_accuracy)
			shooter.rotation.z = original_shooter_rotation.z + randf_range(-final_accuracy, final_accuracy)

			if Network.is_authority(self):
				Network.send(1, Globals, "RPC_request_spawn_bullet", [shooter.global_position, shooter.global_transform.basis.y, human.player.get_path(), self.get_path()])

	var mult = 1.0
	if human.input_movement_state == 2 and offhand_point_occupied:
		mult -= 0.2
	if human.input_is_crouching:
		mult -= 0.1

	var force = shooter.global_transform.basis.z * recoil
	force -= shooter.global_transform.basis.y * recoil
	force *= mult

	if Network.is_authority(self):
		apply_impulse(force, Vector3.ZERO)
		if anchor is RigidBody3D:
			anchor.apply_impulse(force, Vector3.ZERO)


## 闪光弹起爆（所有端接收；仅主机结算受害者并下发致盲）：
##   · 视觉/音效：原版 FLASH GRENADE 的 flash_explosion 特效（spawn_effect 自动广播到所有客户端）
##   · 受害者：枪口正前方 135° 锥形内、18m 内、视线未被遮挡的人类闪光 5s；戴防毒面具者闪光 2s
##   · 锥形之外（其余角度）不闪，但所有端都能看到枪口处的 flash_explosion 特效
func RPC_sp_ks23_flash(_remote_id: int, origin: Vector3, forward: Vector3, shooter_path: String) -> void:
	if not Network.is_host:
		return
	var fwd: Vector3 = forward.normalized()
	if fwd.length() < 0.5:
		fwd = Vector3.FORWARD
	var g = get_node_or_null("/root/Globals")
	if g == null:
		return
	if g.get("main") != null and is_instance_valid(g.get("main")) and g.get("main").get("world") != null:
		Globals.spawn_effect(FLASH_EXPLOSION_EFFECT, origin, fwd)
	var ks = get_node_or_null("/root/SpKs23")
	if ks == null:
		return
	var shooter_human: Human = null
	var shooter_node = get_node_or_null(shooter_path)
	if shooter_node is Human:
		shooter_human = shooter_node
	var humans: Array = Globals.get_all_humans()
	var victims: Array = compute_flash_victims(origin, fwd, shooter_human, humans)
	print("[SpKs23] flash fired at muzzle %s: victims=%d/%d" % [str(origin), victims.size(), humans.size()])
	for v in victims:
		var h: Human = v["human"]
		Network.send(h.id, ks, "RPC_sp_ks23_flash_victim", [h.get_path(), float(v["strength"])])


## 计算闪光弹受害者：返回 [{human, duration, strength, off_angle}]（供主机下发致盲；也便于离线测试）
func compute_flash_victims(origin: Vector3, forward: Vector3, shooter_human: Human, humans: Array) -> Array:
	var out: Array = []
	var fwd: Vector3 = forward.normalized()
	if fwd.length() < 0.5:
		fwd = Vector3.FORWARD
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	for hv in humans:
		if hv == null or not is_instance_valid(hv) or not (hv is Human):
			continue
		var h: Human = hv
		if h == shooter_human:
			continue
		if not bool(h.get("alive")):
			continue
		var has_gas := bool(h.get("has_gasmask"))
		var eyes_node = h.get("eyespoint")
		if eyes_node == null or not (eyes_node is Node3D):
			continue
		var eye_node := eyes_node as Node3D
		var eye: Vector3 = eye_node.global_position
		var to_eye: Vector3 = eye - origin
		var dist: float = to_eye.length()
		if dist < 0.05 or dist > FLASH_MAX_DIST:
			continue
		var dir_eye: Vector3 = to_eye / dist
		# 1) 必须在枪口正前方 135° 锥形内（半角 67.5°）
		var off_angle: float = rad_to_deg(acos(clampf(fwd.dot(dir_eye), -1.0, 1.0)))
		if off_angle > FLASH_CONE_HALF_DEG:
			continue
		# 2) 枪口到眼睛的视线不能被墙体/道具挡住（与子弹同一套碰撞层）
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(origin, eye)
			q.collision_mask = 727
			q.collide_with_areas = false
			q.collide_with_bodies = true
			q.exclude = [self.get_rid()]
			var res: Dictionary = space.intersect_ray(q)
			if not res.is_empty():
				var col = res.get("collider")
				var blocked := true
				if col is HumanBone:
					var bh := col as HumanBone
					if bh.human == h or bh.human == shooter_human:
						blocked = false
				if blocked:
					continue
		# 3) 在 135° 锥形内即致盲：普通目标 5s（strength=0.75），戴防毒面具者 2s（strength=0.30）；
		#    之后由原版每 0.4s -0.06 自然衰减；与目标朝向无关
		var dur := FLASH_GASMASK_TIME if has_gas else FLASH_FULL_TIME
		var strength: float = clampf(dur * FLASH_DECAY_RATE, 0.0, 1.0)
		out.append({"human": h, "duration": dur, "strength": strength, "off_angle": off_angle, "gasmask": has_gas})
	return out
