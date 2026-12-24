extends "res://support_hand_ik.gd"
# Run after AnimationTree on the SWAT skeleton; follow the existing procedural
# weapon anchor without modifying gameplay aim, collision, or hit zones.
var character
var is_left=false
var use_support=true

func _process_modification() -> void:
	solve()
func _process_modification_with_delta(_delta: float) -> void:
	solve()
func solve() -> void:
	var sk=get_skeleton()
	if sk and sk.find_bone("RightHandIndex1")<0:return
	if not is_instance_valid(sk) or not is_instance_valid(character):return
	var gun=character.gun
	if not is_instance_valid(gun) or not gun.visible:return
	var side="Left" if is_left else "Right"
	var other="Right" if is_left else "Left"
	preload("res://native_grip.gd").pose(sk,self,gun,side,true,gun.gun)
	if use_support:preload("res://native_grip.gd").pose(sk,self,gun,other,false,gun.gun)
