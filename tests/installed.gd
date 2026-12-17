extends RefCounted
# Scene preview only. A separate MegaDot editor process has no game C# runtime.
# Placeholders keep UI nodes passive before the expedition binds its own state.
class PassiveScripts extends ResourceFormatLoader:
	func _get_recognized_extensions() -> PackedStringArray:
		return PackedStringArray(["cs"])
	func _handles_type(kind: StringName) -> bool:
		return kind in [&"Script",&"CSharpScript",&""]
	func _exists(path: String) -> bool:return path.ends_with(".cs")
	func _load(path: String, _original_path: String, _threads: bool, _mode: int):
		if not path.ends_with(".cs"):return ERR_FILE_UNRECOGNIZED
		var empty=GDScript.new()
		empty.source_code="extends Node\nvar _particles=[]\n"
		empty.reload()
		return empty
var placeholder=PassiveScripts.new()
func mount(pack,extension):
	ResourceLoader.add_resource_format_loader(placeholder,true)
	ResourceLoader.set_abort_on_missing_resources(false)
	if extension and not ClassDB.class_exists("SpineSprite"):
		if GDExtensionManager.load_extension(extension)!=GDExtensionManager.LOAD_STATUS_OK:return false
	return ProjectSettings.load_resource_pack(pack,false)
func release():
	ResourceLoader.remove_resource_format_loader(placeholder)
