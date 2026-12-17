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
    var demo = load("res://SpireFrontier/demo/frontier.tscn")
    if demo == null or not FileAccess.file_exists("res://SpireFrontier/demo/world.json"):
        push_error("Missing expedition resources")
        quit(1)
        return
    for item in ["moonrise","sanctum","smithy","glasshouse","embers","pilgrim"]:
        var image = load("res://SpireFrontier/demo/art/camp/" + item + ".png")
        if not image is Texture2D or image.get_width()<1000:
            push_error("Invalid camp art " + item)
            quit(1)
            return
    for item in ["bite.png","nibbit_tooth.svg","mawler_tooth.svg"]:
        if not load("res://SpireFrontier/demo/art/"+item) is Texture2D:
            push_error("Missing beast art "+item)
            quit(1)
            return
    var actor = load("res://SpireFrontier/demo/wild_actor.tscn")
    var data = JSON.parse_string(FileAccess.get_file_as_string("res://SpireFrontier/demo/wildlife.json"))
    if not actor is PackedScene or not data is Dictionary or data.size()<14:
        push_error("Missing forest enemies")
        quit(1)
        return
    for key in data:
        var unit = actor.instantiate()
        unit.configure(key,data[key].size)
        if unit.frames.size()!=3 or not unit.art.texture or not unit.art.texture.atlas:
            push_error("Missing animation frames for "+key)
            quit(1)
            return
        unit.free()
    var ui = demo.instantiate()
    var view = load("res://SpireFrontier/demo/native.gd")
    var ready = ui.has_method("render") and view != null and view.can_instantiate()
    ui.free()
    if not ready:
        push_error("Expedition script unavailable")
        quit(1)
        return
    print("SpireFrontier pack check OK")
    quit(0)
