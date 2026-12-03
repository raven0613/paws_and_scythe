extends RefCounted

const RecordJSON = preload("res://src/service/run_records/record_json.gd")
const Config = preload("res://src/configs/run_records/record_config.gd")

# 寫入目前這一場的固定檔案，取代前一版與上一場的紀錄。
static func save(document: Dictionary, directory: String = Config.DIRECTORY) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var path := directory.path_join(Config.FILE_NAME)
	error = write_json(path + ".tmp", document)
	if error != OK:
		return error
	return DirAccess.rename_absolute(path + ".tmp", path)

static func write_json(path: String, document: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(RecordJSON.stringify(document))
	file.flush()
	var error := file.get_error()
	file.close()
	return error
