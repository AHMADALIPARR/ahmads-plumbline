# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
extends SceneTree
var failures := 0
func require(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
func native(args: PackedStringArray) -> Dictionary:
	var output: Array = []
	var code := OS.execute(OS.get_environment("DREAMPLANET_NATIVE"),args,output,true)
	return {"code":code,"value":str(output[0]).strip_edges() if output.size()>0 else ""}
func _initialize() -> void:
	require(DreamPlanetBench.gf_mul(0x57,0x83) == 0xc1,"known vector")
	require(DreamPlanetBench.gf_mul(-1,3) == -1,"out of range")
	require(DreamPlanetBench.gf_mul(256,1) == -1,"out of range")
	require(DreamPlanetBench.gf_batch_checksum(0) == -1,"invalid batch")
	var ref: Dictionary = native(PackedStringArray(["gf-table"]))
	var buffer := PackedByteArray()
	buffer.resize(65536)
	for a in range(256):
		for b in range(256):
			var v = DreamPlanetBench.gf_mul(a,b)
			require(v >= 0 and v < 256,"byte")
			buffer[a*256+b]=v
	var actual := buffer.hex_encode()
	require(ref.code == 0 and actual == ref.value,"all 65,536 native values")
	print("EXTENSION_GF_SHA256\t",actual.sha256_text())
	for repeats in [1, 16, 64]:
		var expect: Dictionary = native(PackedStringArray(["gf-bench",str(repeats)]))
		require(expect.code == 0 and str(DreamPlanetBench.gf_batch_checksum(repeats)) == expect.value,"warmup")
		for sample in range(5):
			var start := Time.get_ticks_usec()
			var x := DreamPlanetBench.gf_batch_checksum(repeats)
			var duration := Time.get_ticks_usec()-start
			require(str(x)==expect.value,"native extension checksum")
			print("BENCH\textension\t",repeats,"\t",sample,"\t",duration,"\t",x)
			start = Time.get_ticks_usec()
			var result: Dictionary = native(PackedStringArray(["gf-bench",str(repeats)]))
			duration = Time.get_ticks_usec()-start
			require(result.code==0 and result.value==expect.value,"process IPC checksum")
			print("BENCH\tipc\t",repeats,"\t",sample,"\t",duration,"\t",result.value)
	print("EXTENSION_FAILURES\t",failures)
	quit(0 if failures==0 else 1)
