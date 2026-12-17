extends SceneTree

# Editor-side validation only. This script is outside the exported asset project.
func _initialize() -> void:
    var path := "res://SpireFrontier/ui/labels.json"
    if not FileAccess.file_exists(path):
        push_error("Missing " + path)
        quit(1)
        return
    var labels = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (labels is Dictionary):
        push_error("Invalid labels")
        quit(1)
        return
    for lang in ["zhs", "eng"]:
        for key in ["base", "travel", "upgrade"]:
            if str(labels.get(lang, {}).get(key, "")).is_empty():
                push_error("Missing %s.%s" % [lang, key])
                quit(1)
                return
    print("SpireFrontier pack check OK")
    quit(0)
