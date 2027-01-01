# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends SceneTree
var failures := 0
func require(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		failures += 1
func key(scene: Node,keycode: int) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	scene._unhandled_key_input(event)
func _initialize() -> void:
	call_deferred("check_scene")
func check_scene() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	require(scene.qualified and scene.history.size()==13 and scene.selected==2,"initial verified scene")
	key(scene,KEY_UP)
	require(scene.simulation_tick==1,"advance simulation index")
	key(scene,KEY_DOWN)
	require(scene.simulation_tick==0,"reverse display index")
	key(scene,KEY_RIGHT)
	require(scene.selected==3 and scene.simulation_tick==0 and scene.history.size()==13,"select next scenario")
	key(scene,KEY_LEFT)
	require(scene.selected==2,"select previous")
	key(scene,KEY_SPACE)
	require(scene.playing,"play")
	scene._process(0.50)
	require(scene.simulation_tick==1,"display clock step")
	key(scene,KEY_SPACE)
	var before: int = scene.simulation_tick
	scene._process(1.0)
	require(not scene.playing and scene.simulation_tick==before,"pause prevents index step")
	require(not scene.host.authorized_for_world_commit(),"no authority")
	print("SCENE_CONTROL_FAILURES\t",failures)
	print("SCENE_CONTROL_CASES\t9")
	quit(0 if failures==0 else 1)
