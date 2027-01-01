# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.qualified or scene.history.size() != 13:
		printerr("Capture requires qualified visible scene")
		quit(1)
		return
	scene.simulation_tick = 7
	scene.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var dest := OS.get_environment("DREAMPLANET_CAPTURE")
	if dest.is_empty() or image.is_empty():
		quit(1)
		return
	var rc := image.save_png(dest)
	print("CAPTURE\t", image.get_width(), "\t", image.get_height(), "\t", rc)
	quit(0 if rc == OK else 1)
