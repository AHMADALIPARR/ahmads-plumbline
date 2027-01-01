# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends SceneTree
const IPC = preload("res://ipc.gd")
var errors := 0
func require(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		errors += 1

func _initialize() -> void:
	var host = IPC.new()
	var prior: Dictionary = host.go_check(true)
	require(prior.code == 0 and prior.text == "STREAM_1_VERIFIED\t480\nSTREAM_2_VERIFIED\t1", "prior Go stream")
	print("PRIOR_GO\t", prior.code, "\t", prior.text.replace("\n", "|"))
	var omega: Dictionary = host.omega_check()
	require(host.omega_valid(omega), "Omega native transition verification")
	print("OMEGA\t",omega.code,"\t",omega.text.replace("\n","|"))
	var omega_bad: Dictionary = host.omega_check(true)
	require(omega_bad.code != 0, "Omega stage tamper rejected")
	print("OMEGA_TAMPER\t",omega_bad.code)
	var admission: Dictionary = host.go_check(false)
	require(admission.code == 0 and admission.text == "STREAM_1_VERIFIED\t96\nSTREAM_2_VERIFIED\t1", "new Go stream")
	print("DREAMPLANET_GO\t", admission.code, "\t", admission.text.replace("\n", "|"))
	var negative: Dictionary = host.go_check(false, true)
	require(negative.code != 0, "tampered Go stream")
	print("GO_TAMPER\t", negative.code)
	var expected := FileAccess.get_file_as_string(host.path("expected-traces.tsv")).strip_edges().split("\n")
	require(expected.size() == 8, "scenario count")
	for i in range(expected.size()):
		var fields := expected[i].split("\t")
		var result: Dictionary = host.trace(i)
		require(fields.size() == 4 and result.code == 0 and result.text == fields[3], "C99 fixture")
		print("CA\t", i, "\t", result.text)
	var gf: Dictionary = host.run(host.native, PackedStringArray(["gf-table"]))
	require(gf.code == 0 and gf.text == FileAccess.get_file_as_string(host.path("gf-reference.hex")).strip_edges() and gf.text.length() == 131072, "ParrMath exhaustive output")
	print("GF_SHA256\t", gf.text.sha256_text())
	var vms := FileAccess.get_file_as_string(host.path("vm.tsv")).strip_edges().split("\n")
	for id in range(vms.size()):
		var vm: Dictionary = host.run(host.native, PackedStringArray(["vm", str(id)]))
		require(vm.code == 0 and str(id) + "\t" + vm.text == vms[id], "Vanish VM fixture")
		print("VM\t", id, "\t", vm.text)
	var auth: Dictionary = host.run(host.native, PackedStringArray(["authority"]))
	require(auth.code == 0 and auth.text == "1" and not host.authorized_for_world_commit(), "authority denied")
	print("AUTHORITY\tUNADMITTED\t", auth.text)
	var invalid: Dictionary = host.trace(1000)
	require(invalid.code != 0, "invalid scenario")
	print("INVALID_SCENARIO\tREJECTED")
	print("FAILURES\t", errors)
	quit(0 if errors == 0 else 1)
