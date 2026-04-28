extends Control
## 综合功能 Demo
## 演示加密 + 压缩 + 原子写入 + 迁移 + UI 的完整工作流

const TEST_SLOT := 9  # 使用槽位 9 避免覆盖用户数据

@onready var _log: RichTextLabel = $VBox/Log
@onready var _enc_check: CheckBox = $VBox/Options/EncCheck
@onready var _comp_check: CheckBox = $VBox/Options/CompCheck
@onready var _atomic_check: CheckBox = $VBox/Options/AtomicCheck
@onready var _backup_check: CheckBox = $VBox/Options/BackupCheck

func _ready() -> void:
	_log.bbcode_enabled = true
	_append("[b]综合功能 Demo[/b]")
	_append("FORMAT_VERSION = %d\n" % SaveWriter.FORMAT_VERSION)
	_enc_check.button_pressed = true
	_comp_check.button_pressed = true
	_atomic_check.button_pressed = true

func _on_save_pressed() -> void:
	_append("\n[b]── 保存测试 ──[/b]")
	var opts := SaveWriter.WriteOptions.new()
	opts.game_version        = "1.0.0"
	opts.encryption_enabled  = _enc_check.button_pressed
	opts.encryption_key      = "demo-secret-key"
	opts.encryption_mode     = "aes_gcm"
	opts.compression_enabled = _comp_check.button_pressed
	opts.compression_mode    = "gzip"
	opts.atomic_write_enabled = _atomic_check.button_pressed
	opts.backup_enabled      = _backup_check.button_pressed

	var payload := {
		"player": { "hp": 100, "name": "Hero", "score": 9999 },
		"level":  { "current": 5, "unlocked": [1,2,3,4,5] },
	}

	var path := "user://saves/slot_%02d.json" % TEST_SLOT
	var ok := SaveWriter.write_json(payload, path, opts)

	_append("加密：%s | 压缩：%s | 原子写入：%s | 备份：%s" % [
		_yn(opts.encryption_enabled), _yn(opts.compression_enabled),
		_yn(opts.atomic_write_enabled), _yn(opts.backup_enabled)
	])
	if ok:
		_append("[color=green]✓ 保存成功：%s[/color]" % path)
		var size := FileAccess.open(path, FileAccess.READ).get_length() if FileAccess.file_exists(path) else 0
		_append("文件大小：%d 字节" % size)
	else:
		_append("[color=red]✗ 保存失败[/color]")

func _on_load_pressed() -> void:
	_append("\n[b]── 加载测试 ──[/b]")
	var path := "user://saves/slot_%02d.json" % TEST_SLOT
	if not FileAccess.file_exists(path):
		_append("[color=red]文件不存在，请先保存[/color]")
		return

	var opts := SaveWriter.ReadOptions.new()
	opts.encryption_key = "demo-secret-key" if _enc_check.button_pressed else ""

	var payload := SaveWriter.read_json(path, opts)
	if payload.is_empty():
		_append("[color=red]✗ 加载失败（解密/解压错误）[/color]")
		return

	_append("[color=green]✓ 加载成功[/color]")
	_append("数据：" + JSON.stringify(payload, "  "))

func _on_wrong_key_pressed() -> void:
	_append("\n[b]── 错误密钥测试（验证完整性保护）──[/b]")
	var path := "user://saves/slot_%02d.json" % TEST_SLOT
	if not FileAccess.file_exists(path):
		_append("[color=red]文件不存在，请先保存[/color]")
		return
	var opts := SaveWriter.ReadOptions.new()
	opts.encryption_key = "wrong-key-12345"
	var payload := SaveWriter.read_json(path, opts)
	if payload.is_empty():
		_append("[color=green]✓ 正确：错误密钥被拒绝（完整性验证通过）[/color]")
	else:
		_append("[color=red]✗ 警告：错误密钥未被检测到[/color]")

func _on_cleanup_pressed() -> void:
	var path := "user://saves/slot_%02d.json" % TEST_SLOT
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_append("\n[color=orange]已清理测试文件[/color]")

func _on_compression_bench_pressed() -> void:
	_append("\n[b]── Payload / 压缩 / 加密基准测试 ──[/b]")

	# 生成大数据：模拟 1000 个 NPC 的存档数据（高重复性，适合压缩）
	var big_payload: Dictionary = {}
	var npcs: Array = []
	for i in range(1000):
		npcs.append({
			"id": i,
			"name": "NPC_%04d" % i,
			"hp": 100,
			"mp": 50,
			"level": (i % 20) + 1,
			"position": { "x": float(i * 3), "y": 0.0, "z": float(i * 2) },
			"inventory": ["sword", "shield", "potion", "potion", "potion"],
			"flags": { "alive": true, "hostile": (i % 3 == 0), "quest_giver": (i % 10 == 0) },
			"stats": { "str": 10, "dex": 8, "int": 6, "vit": 12 },
		})
	big_payload["npcs"] = { "list": npcs }
	big_payload["world"] = {
		"seed": 123456789,
		"time": 72000,
		"weather": "sunny",
		"tiles": range(500),  # 500 个地图格子
	}

	var pretty_envelope := {
		"_meta": {
			"version": SaveWriter.FORMAT_VERSION,
			"saved_at": Time.get_unix_time_from_system(),
			"game_version": "bench",
			"payload_format": SaveWriter.PAYLOAD_FORMAT_JSON_COMPACT,
			"body_encoding_version": SaveWriter.BODY_ENCODING_VERSION,
		}
	}
	for key in big_payload:
		pretty_envelope[key] = big_payload[key]

	var variants := [
		{
			"label": "pretty JSON（人工可读基线）",
			"path": "user://saves/bench_pretty.json",
			"manual_pretty": true,
			"read_key": "",
		},
		{
			"label": "compact JSON",
			"path": "user://saves/bench_compact.json",
			"opts": _make_bench_opts(SaveWriter.PAYLOAD_FORMAT_JSON_COMPACT, false, false),
			"read_key": "",
		},
		{
			"label": "compact JSON + gzip",
			"path": "user://saves/bench_compact_gzip.json",
			"opts": _make_bench_opts(SaveWriter.PAYLOAD_FORMAT_JSON_COMPACT, true, false),
			"read_key": "",
		},
		{
			"label": "variant binary",
			"path": "user://saves/bench_variant_binary.json",
			"opts": _make_bench_opts(SaveWriter.PAYLOAD_FORMAT_VARIANT_BINARY, false, false),
			"read_key": "",
		},
		{
			"label": "variant binary + gzip",
			"path": "user://saves/bench_variant_binary_gzip.json",
			"opts": _make_bench_opts(SaveWriter.PAYLOAD_FORMAT_VARIANT_BINARY, true, false),
			"read_key": "",
		},
		{
			"label": "variant binary + gzip + AES-GCM",
			"path": "user://saves/bench_variant_binary_secure.json",
			"opts": _make_bench_opts(SaveWriter.PAYLOAD_FORMAT_VARIANT_BINARY, true, true),
			"read_key": "bench-key",
		},
	]

	var benchmark_results: Array = []
	for entry in variants:
		var target_path := str(entry["path"])
		var ok := false
		if entry.get("manual_pretty", false):
			var file := FileAccess.open(target_path, FileAccess.WRITE)
			if file != null:
				file.store_buffer(JSON.stringify(pretty_envelope, "\t").to_utf8_buffer())
				ok = true
		else:
			ok = SaveWriter.write_json(big_payload, target_path, entry["opts"])
		var size := _file_size(target_path)
		benchmark_results.append({
			"label": entry["label"],
			"path": target_path,
			"ok": ok,
			"size": size,
			"read_key": str(entry.get("read_key", "")),
		})

	var baseline_size := maxi(1, int(benchmark_results[0]["size"]))
	_append("数据规模：1000 个 NPC + 世界数据")
	for result in benchmark_results:
		var ratio := 100.0 * (1.0 - float(result["size"]) / float(baseline_size))
		_append("%s： [color=%s]%s[/color]（相对 pretty %.1f%%）" % [
			result["label"],
			"green" if bool(result["ok"]) else "red",
			_fmt_size(int(result["size"])),
			ratio
		])

	for result in benchmark_results:
		if not bool(result["ok"]):
			continue
		var read_opts := SaveWriter.ReadOptions.new()
		read_opts.encryption_key = str(result["read_key"])
		var loaded := SaveWriter.read_json(str(result["path"]), read_opts)
		var npc_count: int = (loaded.get("npcs", {}) as Dictionary).get("list", []).size()
		if npc_count == 1000:
			_append("[color=green]✓ 读取验证通过：%s[/color]" % result["label"])
		else:
			_append("[color=red]✗ 读取验证失败：%s（NPC=%d）[/color]" % [result["label"], npc_count])

	for result in benchmark_results:
		var p := str(result["path"])
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _make_bench_opts(payload_format: String, enable_gzip: bool, enable_aes: bool) -> SaveWriter.WriteOptions:
	var opts := SaveWriter.WriteOptions.new()
	opts.game_version = "bench"
	opts.payload_format = payload_format
	opts.atomic_write_enabled = false
	opts.compression_enabled = enable_gzip
	opts.compression_mode = "gzip"
	opts.encryption_enabled = enable_aes
	opts.encryption_key = "bench-key"
	opts.encryption_mode = "aes_gcm"
	return opts

func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else 0

func _fmt_size(bytes: int) -> String:
	if bytes >= 1024:
		return "%.1f KB (%d B)" % [bytes / 1024.0, bytes]
	return "%d B" % bytes

func _yn(v: bool) -> String:
	return "[color=green]是[/color]" if v else "[color=gray]否[/color]"

func _append(text: String) -> void:
	_log.append_text(text + "\n")
