@tool
extends EditorPlugin

var _exporter := StoryExport.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)


class StoryExport extends EditorExportPlugin:
	const BOOKS := preload("res://scripts/story/yarn_script_runtime.gd")

	func _get_name() -> String:
		return "PlayableYarnBooks"

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		var edition := BOOKS.STANDALONE_BOOKS if features.has("prologue_demo") else BOOKS.MAIN_BOOKS
		for path: String in edition:
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "Story", "Missing Yarn book: " + path)
				continue
			add_file(path, file.get_buffer(file.get_length()), false)
