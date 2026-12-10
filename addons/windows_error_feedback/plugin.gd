@tool
extends EditorPlugin

var windows_export := WindowsExport.new()


func _enter_tree() -> void:
	add_export_plugin(windows_export)


func _exit_tree() -> void:
	remove_export_plugin(windows_export)


class WindowsExport extends EditorExportPlugin:
	const SOURCE := "res://addons/windows_error_feedback/launcher/LocalErrorWindow.cs"
	var executable := ""
	var embedded := false
	var prologue := false

	func _get_name() -> String:
		return "FiveMinuteMoreWindowsErrorWindow"

	func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
		if path.begins_with("res://addons/windows_error_feedback/"):
			skip()

	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		executable = ""
		if "windows" not in features:
			return
		embedded = bool(get_option("binary_format/embed_pck"))
		# Godot stages embedded Windows exports as <name>.tmp, then publishes them as .exe.
		var extension := path.get_extension().to_lower()
		if extension != "exe" and not (embedded and extension == "tmp"):
			return
		executable = path if path.is_absolute_path() else ProjectSettings.globalize_path("res://" + path)
		prologue = "prologue_demo" in features

	func _export_end() -> void:
		if executable.is_empty():
			return
		var output := executable.replace("/", "\\")
		executable = ""
		var stem := output.get_basename()
		var source_pack := stem + ".pck"
		if not FileAccess.file_exists(output) or (not embedded and not FileAccess.file_exists(source_pack)):
			return # The platform already reports an incomplete export.
		if not is_native_binary(output):
			fail("The platform did not produce a new native game executable. The previous launcher will not be installed as an engine.")
			return
		var compiler := OS.get_environment("WINDIR").path_join("Microsoft.NET/Framework64/v4.0.30319/csc.exe")
		if not FileAccess.file_exists(compiler):
			fail("Windows' .NET Framework compiler was not found. Build this Windows preset on Windows 10/11.")
			return
		var staging := stem + ".launcher-%d-%d.exe" % [OS.get_process_id(), Time.get_ticks_usec()]
		var arguments := PackedStringArray(["/nologo", "/target:winexe", "/platform:anycpu", "/optimize+", "/codepage:65001", "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll", "/reference:System.Web.Extensions.dll", "/out:" + staging])
		var icon := str(get_option("application/icon"))
		if icon.get_extension().to_lower() == "ico" and FileAccess.file_exists(icon):
			arguments.append("/win32icon:" + ProjectSettings.globalize_path(icon).replace("/", "\\"))
		if prologue:
			arguments.append("/define:PROLOGUE")
		if not embedded:
			arguments.append("/define:EXTERNAL_PACK")
		var version_source := staging.get_basename() + ".cs"
		var metadata := FileAccess.open(version_source, FileAccess.WRITE)
		if metadata == null:
			fail("Could not write build metadata beside " + output)
			return
		var version_info := {
			"InformationalVersion": str(ProjectSettings.get_setting("application/config/version", "unknown")),
			"Product": str(get_option("application/product_name")),
			"Company": str(get_option("application/company_name")),
			"Description": str(get_option("application/file_description")),
			"FileVersion": str(get_option("application/file_version")),
		}
		for key: String in version_info:
			if not str(version_info[key]).is_empty():
				metadata.store_line("[assembly: System.Reflection.Assembly%s(%s)]" % [key, JSON.stringify(version_info[key])])
		metadata.close()
		arguments.append(version_source)
		arguments.append(ProjectSettings.globalize_path(SOURCE).replace("/", "\\"))
		var compiler_output := []
		var compiler_exit := OS.execute(compiler, arguments, compiler_output, true)
		DirAccess.remove_absolute(version_source)
		if compiler_exit != 0:
			fail("Could not compile the local error window: " + "\n".join(compiler_output))
			return
		var moves := [PackedStringArray([output, stem + ".engine.exe"])]
		if not embedded:
			moves.append(PackedStringArray([source_pack, stem + ".engine.pck"]))
		moves.append(PackedStringArray([staging, output]))
		if not install(moves, staging.get_basename() + ".bak"):
			DirAccess.remove_absolute(staging)

	# A failed retry must not rename a stale, managed launcher to the engine and recurse.
	func is_native_binary(path: String) -> bool:
		var file := FileAccess.open(path, FileAccess.READ)
		if not file or file.get_length() < 256 or file.get_16() != 0x5a4d:
			return false
		file.seek(0x3c)
		var pe := file.get_32()
		if pe + 256 > file.get_length():
			return false
		file.seek(pe)
		if file.get_32() != 0x4550:
			return false
		file.seek(pe + 24)
		var format := file.get_16()
		if format not in [0x10b, 0x20b]:
			return false
		# Data directory 14 is the CLR header. Native Godot templates have no CLR header.
		file.seek(pe + 24 + (112 if format == 0x20b else 96) + 14 * 8)
		return file.get_32() == 0

	func install(moves: Array, backup_stem: String) -> bool:
		var completed: Array[PackedStringArray] = []
		var backups: Array[String] = []
		for move: PackedStringArray in moves:
			var from := move[0]
			var to := move[1]
			var error := OK
			if FileAccess.file_exists(to):
				var backup := backup_stem + str(backups.size())
				error = DirAccess.rename_absolute(to, backup)
				if error == OK:
					completed.append(PackedStringArray([to, backup]))
					backups.append(backup)
			if error == OK:
				error = DirAccess.rename_absolute(from, to)
			if error != OK:
				completed.reverse()
				for previous in completed:
					if DirAccess.rename_absolute(previous[1], previous[0]) != OK:
						fail("Could not restore %s from %s." % [previous[0], previous[1]])
				fail("Could not install %s (%s). Close any running copy and export again." % [to, error_string(error)])
				return false
			completed.append(move)
		for backup in backups:
			DirAccess.remove_absolute(backup)
		return true

	func fail(message: String) -> void:
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "Local error window", message)
		var args := OS.get_cmdline_args()
		if "--export-release" in args or "--export-debug" in args:
			var tree := Engine.get_main_loop() as SceneTree
			# The editor finishes its own success path after this callback returns.
			tree.quit.call_deferred(1)
