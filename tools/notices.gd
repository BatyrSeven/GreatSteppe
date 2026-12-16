extends SceneTree

# Bundle the notices for the exact engine used for the export.
func _initialize() -> void:
	var file := FileAccess.open("res://builds/Godot-licenses.txt",FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_line("Great Steppe | Godot Engine " + Engine.get_version_info().string)
	file.store_line(Engine.get_license_text())
	for entry: Dictionary in Engine.get_copyright_info():
		file.store_line("\n"+entry.name)
		for part: Dictionary in entry.parts:
			file.store_line(", ".join(part.files))
			file.store_line("\n".join(part.copyright))
			file.store_line(part.license)
	var licenses := Engine.get_license_info()
	for name: String in licenses:
		file.store_line("\n"+name+"\n"+licenses[name])
	file.close()
	quit()
