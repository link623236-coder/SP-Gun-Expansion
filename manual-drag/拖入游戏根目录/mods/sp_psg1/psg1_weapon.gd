extends "res://objects/items/weapons/weapon_standard.gd"
## PSG-1 专用武器脚本（继承原版 SVD 的 weapon_standard.gd）：
## 1) 拉栓动作细化为「移手 → 握柄 → 后拉 → 到底停顿 → 松手复进 → 回位」六段，并与枪机/拉机柄网格、音效严格同步：
##    - 副手从护木移到 PSG-1 左侧拉机柄握点 psg1_rack_point（原版 SVD 的 rack_point 每帧被同步回右侧原位，不能用）；
##    - 握住停顿 → 后拉声（空弹匣时为空仓声）+ 枪机/拉机柄网格后移（anim_slide_manager parameters/blend_position 0→1，
##      attach.gd 按同一参数把 psg1_bolt 沿枪管向后平移 BOLT_TRAVEL），副手同时沿 rack_point → rack_point_back 后拉；
##    - 拉到底短暂停顿 → 松手：复进声 + 枪机/拉机柄前冲（1→0），副手跟随拉机柄回到 rack_point；
##    - 复进到底时 cycle_round 从弹匣取一发上膛，恢复瞄准偏移。
## 2) 其余（逐发射击时枪机后坐-复进、装/卸弹匣、空仓提示等）全部沿用原版 weapon_standard.gd 逻辑。

@export var rack_grip_time: float = 0.16     # 副手从护木移到拉机柄
@export var rack_grip_hold: float = 0.05     # 握住停顿
@export var rack_pull_time: float = 0.14     # 后拉行程（与枪机后拉同步）
@export var rack_back_hold: float = 0.05     # 拉到底停顿
@export var rack_return_time: float = 0.22   # 复进行程（副手随拉机柄前推）


func _restore_holding_offset() -> void:
	holding_aim_offset = holding_offset


func _restore_saved_offset(v) -> void:
	holding_aim_offset = v


func RPC_secondary_action_sequence(_remote_id: int, off_arm_path: String, magazine_path: String) -> void:
	var off_arm = get_node_or_null(off_arm_path)
	if off_arm == null:
		return
	var magazine = get_node_or_null(magazine_path)
	var rack_front: Node3D = get_node_or_null("psg1_rack_point")
	if rack_front == null:
		rack_front = get_node_or_null("rack_point")
	var rack_back: Node3D = get_node_or_null("psg1_rack_point_back")
	if rack_front == null:
		return
	if rack_back == null:
		rack_back = rack_front
	weapon_charge_back.pitch_scale = 1.0
	weapon_charge_forward.pitch_scale = 1.0
	var saved_offset = holding_aim_offset
	can_chamber_round = false
	var total: float = rack_grip_time + rack_grip_hold + rack_pull_time + rack_back_hold + rack_return_time
	off_arm.human.player.start_input_queue_cooldown(total + 0.2)
	off_arm.queue_action_callback(_restore_holding_offset)
	off_arm.queue_action_travel(rack_front, rack_grip_time)
	off_arm.queue_action_match(rack_front, rack_grip_hold)
	off_arm.queue_action_callback(_psg1_rack_pull.bind(magazine))
	off_arm.queue_action_travel(rack_back, rack_pull_time)
	off_arm.queue_action_match(rack_back, rack_back_hold)
	off_arm.queue_action_callback(_psg1_rack_release.bind(magazine))
	off_arm.queue_action_travel(rack_front, rack_return_time)
	off_arm.queue_action_callback(_restore_saved_offset.bind(saved_offset))


## 后拉开始：金属后拉声（空弹匣时改为空仓声）+ 枪机/拉机柄后移动画（EASE_IN，越拉越快）
func _psg1_rack_pull(magazine) -> void:
	if magazine == null or magazine.bullets_left <= 0:
		magazine_empty.play_dynamic()
	else:
		weapon_charge_back.play_dynamic()
	if is_instance_valid(anim_slide_manager):
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(anim_slide_manager, slide_anim_parameter_path, 1.0, rack_pull_time)


## 松手复进：复进声 + 枪机/拉机柄前冲（EASE_OUT），到底时 cycle_round 从弹匣取一发上膛
func _psg1_rack_release(magazine) -> void:
	weapon_charge_forward.play_dynamic()
	if is_instance_valid(anim_slide_manager):
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(anim_slide_manager, slide_anim_parameter_path, 0.0, rack_return_time)
		tw.tween_callback(cycle_round.bind(magazine))
	else:
		cycle_round(magazine)
