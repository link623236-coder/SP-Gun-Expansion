extends "res://objects/bullets/bullet.gd"
## KS-23 默认霰弹（buckshot，PELLET）的距离伤害衰减：
##   8m 内 100%，8m → 12m 按平方曲线快速衰减到 0（9m≈56%、10m≈25%、11m≈6%、≥12m 为 0）。
## 其它弹种（TRAUMATIC 等）与其它武器的弹丸完全走原版逻辑，不受影响。
## SpKs23 会把子弹生成器产出的子弹在入树后换成此子类脚本。

const FALLOFF_START := 8.0
const FALLOFF_END := 12.0
## 低致命弹（TRAUMATIC）：原版 TRAUMA 每颗弹丸固定 -0.05 意识 / +0.06 脑震荡；8 弹丸 + 骨骼扩散会让意识跌到 0 而倒地。
## 为保证「只造成晕眩、不致死/不倒地」，命中结算后把 host 端 human.consciousness 下限锁在 0.35（由原版 tick 同步给客户端）。
const TRAUMA_MIN_CONSCIOUSNESS := 0.35


## 被 SpKs23 在子弹节点入树后 set_script 切换过来时，重新绑定原版 @onready 引用
func _ready() -> void:
	if display == null:
		display = get_node_or_null("display") as MeshInstance3D
	if tracer == null:
		tracer = get_node_or_null("tracer") as Line3D
	if tracer_container == null:
		tracer_container = get_node_or_null("tracer_container") as Node3D
	if despawn_timer == null:
		despawn_timer = get_node_or_null("despawn_timer") as Timer
	super._ready()


## 原版 bullet.gd 的 trigger() 接收 new_damage_multiplier 但未写回成员（运行时 bullet.damage_multiplier 始终是 1.0），
## 导致武器的 bullet_damage_multiplier 不生效。本脚本是模组统一挂到子弹上的子类，按武器把倍率落到子弹上：
##   · KS-23 低致命弹（TRAUMATIC）：按传入倍率覆盖（0.08），默认鹿弹保持游戏原本行为（1.0）；
##   · PKM（v0.2.2）：按传入倍率覆盖（1.45），使「单发伤害 = 原伤害 × 1.45」真正生效；
##   · 其余武器：1.0（同时复位对象池复用子弹上一发的残留值）。
func trigger(new_type: int, new_position: Vector3, new_velocity: Vector3, new_damage_multiplier: float, new_owner_player, new_owner_item):
	super.trigger(new_type, new_position, new_velocity, new_damage_multiplier, new_owner_player, new_owner_item)
	damage_multiplier = 1.0
	if new_owner_item != null and is_instance_valid(new_owner_item):
		var oid = new_owner_item.get("id")
		if oid != null:
			var sid := String(oid)
			if new_type == TYPE.TRAUMATIC and sid == "ks23":
				damage_multiplier = new_damage_multiplier
			elif sid == "pkm":
				damage_multiplier = new_damage_multiplier


func falloff_factor(dist: float) -> float:
	if dist <= FALLOFF_START:
		return 1.0
	if dist >= FALLOFF_END:
		return 0.0
	var t: float = (dist - FALLOFF_START) / (FALLOFF_END - FALLOFF_START)
	return (1.0 - t) * (1.0 - t)


func RPC_hit_humanbone(remote_id: int, collider_path: String, new_velocity: Vector3, impact_position: Vector3, impact_normal: Vector3, owner_player_path: String):
	# 主机在结算伤害前按飞行距离缩放伤害倍率（原版公式 damage = velocity/8 * damage_multiplier）
	var saved := damage_multiplier
	var is_ks23 := owner_item != null and is_instance_valid(owner_item) and owner_item.get("id") != null and String(owner_item.get("id")) == "ks23"
	if type == TYPE.PELLET and is_ks23:
		var dist: float = init_position.distance_to(impact_position)
		damage_multiplier = saved * falloff_factor(dist)
	var ks_trauma := is_ks23 and type == TYPE.TRAUMATIC
	super.RPC_hit_humanbone(remote_id, collider_path, new_velocity, impact_position, impact_normal, owner_player_path)
	damage_multiplier = saved
	if ks_trauma:
		# 低致命弹：只晕眩。即便多颗弹丸 + 骨骼扩散叠加，也把 host 端意识锁在下限之上（不进入倒地/死亡）
		var col = get_node_or_null(collider_path)
		if col != null and col is HumanBone:
			var hh: Human = (col as HumanBone).human
			if hh != null and is_instance_valid(hh):
				if float(hh.get("consciousness")) < TRAUMA_MIN_CONSCIOUSNESS:
					hh.set("consciousness", TRAUMA_MIN_CONSCIOUSNESS)
