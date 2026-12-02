extends SceneTree
const LAB := preload("res://lab.tscn")
var cases := 0
var failed := 0
var lab: Node2D

func _initialize() -> void:
	call_deferred("run")

func verify(is_ok: bool, desc: String) -> void:
	cases += 1
	print(("PASS " if is_ok else "FAIL ") + desc)
	if not is_ok: failed += 1

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)
	var release := ev.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)

func run() -> void:
	lab = LAB.instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.player_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	lab.player_anim.advance(0)
	lab.pose()
	verify(lab.actors.size() == 4 and lab.player_anim.get_animation_list().size() == 3,"four views share one clip bank")
	var first: Dictionary = lab.actors[0]
	var back: Dictionary = lab.actors[2]
	verify(first.ForearmL.get_parent() == first.UpperArmL,"child follows its actual anatomical elbow parent")
	verify(first.UpperArmL.position.x < 0 and back.UpperArmL.position.x > 0,"anatomical left follows the view instead of mirroring a flat image")
	var old: float = first.UpperArmL.rotation
	lab.player_anim.advance(0.34)
	lab.pose()
	verify(not is_equal_approx(first.UpperArmL.rotation,old),"playing walk moves the actual rig joints")
	var original: Animation = lab.player_anim.get_animation("walk")
	var width: float = absf(first.UpperArmL.position.x)
	key(KEY_TAB)
	lab.pose()
	verify(lab.profile == 1 and absf(first.UpperArmL.position.x)>width and original==lab.player_anim.get_animation("walk"),"Tab swaps proportions without duplicating or replacing the animation")
	key(KEY_4)
	verify(lab.active_face==3,"keyboard focus routes to left view")
	key(KEY_W)
	verify(lab.player_anim.current_animation=="idle","W switches to idle")
	key(KEY_SPACE)
	verify(lab.player_anim.current_animation=="cast" and lab.cast_at==0.0,"Space starts cast via scene input")
	lab.player_anim.advance(0.20)
	lab.tick_cast(0.20)
	verify(lab.cast_pose<0 and lab.flashes==0,"cast winds up without committing early")
	lab.player_anim.advance(0.12)
	lab.tick_cast(0.12)
	verify(is_equal_approx(lab.cast_pose,1) and lab.flashes==1,"motion release and one runtime commit agree at 0.32 seconds")
	key(KEY_SPACE)
	lab.tick_cast(0.20)
	verify(lab.flashes==1,"a second keypress cannot repeat the active cast")
	lab.tick_cast(0.21)
	verify(lab.cast_at<0 and lab.player_anim.current_animation=="idle","recovery returns to the selected locomotion state")
	print("%d/%d cutout lab checks passed" % [cases-failed,cases])
	quit(1 if failed else 0)
