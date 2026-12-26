extends RefCounted
class_name JumpLevelLibrary
## Plain-text player levels, import/export and clipboard share codes.
## Player-made files always live below user:// and never touch res://levels.

const CUSTOM_DIR: String = "user://custom_levels"
const EXPORT_DIR: String = "user://exports"
const SHARE_PREFIX: String = "JUMP1:"
const SHARE_HEADER: String = "jump-level-1"
const CUSTOM_PREFIX: String = "自定义关卡 "


static func _ensure_dir(path: String) -> bool:
	var err: int = DirAccess.make_dir_recursive_absolute(path)
	return err == OK or err == ERR_ALREADY_EXISTS


static func grid_lines(lines: Array) -> Array[String]:
	var result: Array[String] = []
	for line in lines:
		result.append(str(line))
	return result


static func normalize_grid_text(text: String) -> Dictionary:
	var cleaned: String = text.replace("\r\n", "\n").replace("\r", "\n")
	var lines: Array = Array(cleaned.split("\n", true))
	while not lines.is_empty() and str(lines[lines.size() - 1]).strip_edges().is_empty():
		lines.pop_back()
	if lines.size() != LevelController.HEIGHT:
		return {"ok": false, "error": "关卡应有 %d 行，实际 %d 行。" % [LevelController.HEIGHT, lines.size()]}
	var result: Array[String] = []
	for y in range(lines.size()):
		var line: String = str(lines[y])
		if line.length() != LevelController.WIDTH:
			return {"ok": false, "error": "第 %d 行应有 %d 列，实际 %d 列。" % [y + 1, LevelController.WIDTH, line.length()]}
		for x in range(line.length()):
			if not LevelController.ALLOWED_CHARS.contains(line.substr(x, 1)):
				return {"ok": false, "error": "第 %d 行第 %d 列有不支持的字符。" % [y + 1, x + 1]}
		result.append(line)
	var p_count: int = 0
	var g_count: int = 0
	for line in result:
		p_count += line.count("P")
		g_count += line.count("G")
	if p_count != 1 or g_count != 1:
		return {"ok": false, "error": "关卡必须恰好有一个 P 和一个 G。"}
	return {"ok": true, "lines": result}


static func encode_share(lines: Array) -> String:
	var payload: String = SHARE_HEADER + "\n" + "\n".join(grid_lines(lines)) + "\n"
	return SHARE_PREFIX + Marshalls.raw_to_base64(payload.to_utf8_buffer())


static func import_text(text: String) -> Dictionary:
	var source: String = text.strip_edges()
	if source.begins_with(SHARE_PREFIX):
		var raw: PackedByteArray = Marshalls.base64_to_raw(source.substr(SHARE_PREFIX.length()))
		var decoded: String = raw.get_string_from_utf8()
		var decoded_lines: PackedStringArray = decoded.replace("\r\n", "\n").split("\n", true)
		if decoded_lines.is_empty() or str(decoded_lines[0]).strip_edges() != SHARE_HEADER:
			return {"ok": false, "error": "分享码格式不正确。"}
		var joined: String = "\n".join(decoded_lines.slice(1, decoded_lines.size()))
		return normalize_grid_text(joined)
	return normalize_grid_text(text)


static func list_custom_levels() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _ensure_dir(CUSTOM_DIR):
		return result
	var dir := DirAccess.open(CUSTOM_DIR)
	if dir == null:
		return result
	var names: Array[String] = []
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.get_extension().to_lower() == "txt":
			names.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for name in names:
		var path: String = CUSTOM_DIR.path_join(name)
		var validated: Dictionary = normalize_grid_text(FileAccess.get_file_as_string(path))
		if not bool(validated.get("ok", false)):
			continue
		var title: String = name.get_basename()
		result.append({"path": path, "title": title, "theme": 1 if result.size() % 2 == 0 else 2})
	return result


static func save_new_custom(lines: Array) -> Dictionary:
	if not _ensure_dir(CUSTOM_DIR):
		return {"ok": false, "error": "无法建立自定义关卡目录。"}
	var normalized: Dictionary = normalize_grid_text("\n".join(grid_lines(lines)))
	if not bool(normalized.get("ok", false)):
		return {"ok": false, "error": str(normalized.get("error", "关卡无效。"))}
	for number in range(1, 10000):
		var title: String = CUSTOM_PREFIX + "%02d" % number
		var path: String = CUSTOM_DIR.path_join(title + ".txt")
		if FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return {"ok": false, "error": "无法写入自定义关卡：%s" % error_string(FileAccess.get_open_error())}
		for line in normalized["lines"]:
			file.store_line(line)
		file.close()
		return {"ok": true, "path": path, "title": title, "theme": 1 if number % 2 == 1 else 2}
	return {"ok": false, "error": "自定义关卡数量已达上限。"}


static func export_share_file(lines: Array, title: String = "") -> Dictionary:
	if not _ensure_dir(EXPORT_DIR):
		return {"ok": false, "error": "无法建立导出目录。"}
	var stamp: String = Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var base: String = "jump_%s" % stamp
	if not title.strip_edges().is_empty():
		base += "_" + title.validate_filename().replace(" ", "_")
	var path: String = EXPORT_DIR.path_join(base + ".jump.txt")
	var suffix: int = 2
	while FileAccess.file_exists(path):
		path = EXPORT_DIR.path_join("%s_%d.jump.txt" % [base, suffix])
		suffix += 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "无法导出文件：%s" % error_string(FileAccess.get_open_error())}
	var code: String = encode_share(lines)
	file.store_string(code)
	file.close()
	return {"ok": true, "path": path, "share": code}
