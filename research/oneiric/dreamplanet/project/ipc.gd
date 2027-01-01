# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends RefCounted
# Fixed host configuration supplied by the trusted launch script.
# No shell, no dynamic user-provided command or JCL execution.
var native := OS.get_environment("DREAMPLANET_NATIVE")
var go := OS.get_environment("DREAMPLANET_GO")
var evidence := OS.get_environment("DREAMPLANET_EVIDENCE")

func run(executable: String, args: PackedStringArray) -> Dictionary:
	if executable.is_empty() or not executable.is_absolute_path():
		return {"code": -1, "text": "Host configuration absent"}
	var output: Array = []
	var code := OS.execute(executable, args, output, true)
	var result := ""
	for part in output:
		result += str(part)
	return {"code": code, "text": result.strip_edges()}

func path(child: String) -> String:
	return evidence.path_join(child)

func go_check(prior: bool, tamper: bool = false) -> Dictionary:
	if evidence.is_empty() or not evidence.is_absolute_path():
		return {"code": -1, "text": "Evidence configuration absent"}
	var anchor_file := "prior-anchor.txt" if prior else "anchor.txt"
	var anchor := FileAccess.get_file_as_string(path(anchor_file)).strip_edges()
	if anchor.length() != 64:
		return {"code": -1, "text": "Invalid anchor"}
	var args := PackedStringArray(["--tensor-check"])
	if prior:
		args.append_array([path("prior-forecast-policy.tsv"), anchor, path("prior-sources.tsv"), path("prior-forecast-reference.tsv"), path("prior-positive.bin"), path("prior-negative.bin")])
	else:
		args.append_array([path("policy.tsv"), anchor, path("sources.tsv"), path("reference.tsv"), path("tampered.bin") if tamper else path("admitted/positive.bin"), path("admitted/counterexamples.bin")])
	return run(go, args)

func trace(scenario: int) -> Dictionary:
	if scenario < 0 or scenario >= 8:
		return {"code": -1, "text": "Invalid scenario"}
	return run(native, PackedStringArray(["ca", str(scenario)]))

func authorized_for_world_commit() -> bool:
	# Simulation host has deliberately no issuance or commitment operation.
	return false

func omega_check(tamper: bool = false) -> Dictionary:
	return run(go, PackedStringArray(["--omega-trace",path("omega-tampered.tsv") if tamper else path("omega.tsv")]))

func omega_valid(result: Dictionary) -> bool:
	if result.code != 0:
		return false
	for i in range(1,9):
		if not result.text.contains("S%d_TRANSITION_VERIFIED=true" % i):
			return false
	return result.text.contains("BDD_TARGET_TRUTH_TABLE=false") and result.text.contains("INPUT_CIRCUIT_SEMANTIC_EQUIVALENCE=NOT_ESTABLISHED")
