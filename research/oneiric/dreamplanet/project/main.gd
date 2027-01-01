# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends Node2D
const IPC = preload("res://ipc.gd")
const BACK = Color("#100b1c")
const PANEL = Color("#201733")
const INK = Color("#f2ead9")
const SOFT = Color("#b6a7c5")
const AMBER = Color("#f0c778")
const MINT = Color("#8fe0c3")
const DARK = Color("#41324f")
var host = IPC.new()
var scenarios: PackedStringArray = []
var history: PackedStringArray = []
var selected := 2
var simulation_tick := 0
var playing := false
var elapsed := 0.0
var qualified := false
var status := "UNVERIFIED"

func _ready() -> void:
	var old: Dictionary = host.go_check(true)
	var fresh: Dictionary = host.go_check(false)
	qualified = host.omega_valid(host.omega_check()) and old.code == 0 and fresh.code == 0 and old.text == "STREAM_1_VERIFIED\t480\nSTREAM_2_VERIFIED\t1" and fresh.text == "STREAM_1_VERIFIED\t96\nSTREAM_2_VERIFIED\t1"
	scenarios = FileAccess.get_file_as_string(host.path("expected-traces.tsv")).strip_edges().split("\n")
	if qualified and scenarios.size() == 8:
		load_scenario(selected)
	else:
		qualified = false
		status = "EVIDENCE REFUSED"
	queue_redraw()

func load_scenario(index: int) -> void:
	if not qualified or index < 0 or index >= scenarios.size():
		return
	var row := scenarios[index].split("\t")
	var res: Dictionary = host.trace(index)
	if row.size() != 4 or res.code != 0 or res.text != row[3]:
		history.clear()
		status = "REFERENCE MISMATCH"
		return
	history = res.text.split("|")
	selected = index
	simulation_tick = 0
	playing = false
	elapsed = 0.0
	status = "GO + Ω VERIFIED  /  C99 MATCH"
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_RIGHT:
		load_scenario((selected + 1) % 8)
	elif event.keycode == KEY_LEFT:
		load_scenario((selected + 7) % 8)
	elif event.keycode == KEY_SPACE:
		playing = not playing
	elif event.keycode == KEY_UP and not history.is_empty():
		simulation_tick = mini(simulation_tick + 1, history.size() - 1)
	elif event.keycode == KEY_DOWN:
		simulation_tick = maxi(0, simulation_tick - 1)
	queue_redraw()

func _process(delta: float) -> void:
	if playing and not history.is_empty():
		elapsed += delta
		if elapsed >= 0.48:
			elapsed -= 0.48
			simulation_tick = (simulation_tick + 1) % history.size()
			queue_redraw()

func line_text(s: String, x: float, y: float, size: int = 18, color: Color = INK) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x,y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	draw_rect(Rect2(0,0,1100,720), BACK)
	line_text("DREAMPLANET", 48, 61, 35, AMBER)
	line_text("PLUMBLINE  /  symbolic time observatory", 50, 91, 17, SOFT)
	draw_rect(Rect2(48,118,1004,44), PANEL)
	line_text(status, 64, 147, 17, MINT if qualified else AMBER)
	line_text("SIMULATED  •  UNADMITTED", 755,147,16,SOFT)
	draw_rect(Rect2(48,184,450,443), PANEL)
	draw_rect(Rect2(516,184,536,443), PANEL)
	line_text("01  ·  TOROIDAL RING", 67, 216, 19, AMBER)
	line_text("02  ·  QUALIFIED TRAJECTORY", 535, 216, 19, AMBER)
	if history.is_empty():
		line_text("No verified trajectory", 80, 280, 22, SOFT)
		return
	var state := history[simulation_tick]
	var n := state.length()
	var center := Vector2(273,399)
	var radius := 133.0
	var points := PackedVector2Array()
	for i in range(n):
		var angle := TAU * float(i) / float(n) - PI / 2.0
		points.append(center + Vector2(cos(angle),sin(angle)) * radius)
	for i in range(n):
		draw_line(points[i],points[(i+1)%n],DARK,3)
	for i in range(n):
		var live := state[i] == "1"
		draw_circle(points[i],23.0,MINT if live else DARK)
		draw_arc(points[i],23.0,0,TAU,32,AMBER if live else SOFT,2,true)
		line_text(str(i),points[i].x-5,points[i].y+5,13,BACK if live else INK)
	line_text("k = %02d" % simulation_tick,224,410,26,INK)
	line_text("Rule 90   /   width %d" % n,175,446,15,SOFT)
	var cell := 27.0
	var x0 := 605.0
	var y0 := 240.0
	for t in range(history.size()):
		line_text("%02d" % t,548,y0+cell*t+18,14,AMBER if t==simulation_tick else SOFT)
		for i in range(history[t].length()):
			var rect := Rect2(x0+i*(cell+3),y0+t*(cell+1),cell,cell-3)
			draw_rect(rect,MINT if history[t][i]=="1" else DARK)
			if t==simulation_tick:
				draw_rect(rect.grow(1),AMBER,false,1.5)
	line_text("Scenario %d / 8" % (selected+1),66,603,16,SOFT)
	line_text("Time is a simulation index, not authority.",535,603,15,SOFT)
	line_text("← / →  scenario     ↑ / ↓  tick     SPACE  play / pause",49,672,18,INK)
	line_text("GO / PUEIR evidence   ·   C99 generation   ·   no World Tick commit",49,699,14,SOFT)
