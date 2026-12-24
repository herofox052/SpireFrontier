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
    var gallery = load("res://SpireFrontier/demo/event_art.gd")
    var slots = {}
    for file in ["world","harbor","waste","astral","hive","dune","factory","ruins"]:
        var maps = JSON.parse_string(FileAccess.get_file_as_string("res://SpireFrontier/demo/" + file + ".json")).maps
        for area in maps:
            for event in maps[area].events:
                var key = event.get("art","")
                var art = gallery.illustration(key)
                if not key.begins_with(area+"_") or not art or not art.atlas or art.atlas.get_size()!=Vector2(1536,1024):
                    push_error("Invalid event illustration " + event.name)
                    quit(1)
                    return
                var tile = art.atlas.resource_path + str(art.region)
                if slots.has(tile) or not Rect2(Vector2.ZERO,art.atlas.get_size()).encloses(art.region):
                    push_error("Duplicate or invalid event slot " + key)
                    quit(1)
                    return
                slots[tile]=true
    print("Verified event illustrations ",slots.size())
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
    for scene_name in ["finale_actor", "finale_hud"]:
        var node = load("res://SpireFrontier/demo/"+scene_name+".tscn").instantiate()
        if not node.has_method("form" if scene_name=="finale_actor" else "present"):
            push_error("Incomplete finale scene "+scene_name)
            quit(1)
            return
        node.free()
    for module in ["finale_action", "finale_gate_fx", "finale_wild_fx", "finale_meters", "finale_fx", "ninth_door", "door_art", "threshold", "threshold_machine", "threshold_echo", "threshold_organic"]:
        var code = load("res://SpireFrontier/demo/"+module+".gd")
        if not code or not code.can_instantiate():
            push_error("Missing finale script "+module)
            quit(1)
            return
    if not load("res://SpireFrontier/demo/art/dune/reflux.tres") is AtlasTexture or not load("res://SpireFrontier/demo/art/finale/rejected.tres") is AtlasTexture or not load("res://SpireFrontier/demo/mythic_card.tres") is ShaderMaterial:
        push_error("Missing dune / final status card or mythic material")
        quit(1)
        return
    var attacks = load("res://SpireFrontier/demo/finale_action.gd")
    for id in attacks.BEATS:
        var keys = attacks.pose_list(id)
        var sheet = load(attacks.BASE % id)
        if keys.size() != 6 or not sheet is Texture2D:
            push_error("Incomplete attack for boss %s" % id)
            quit(1)
            return
        for key in keys:
            if not Rect2(Vector2.ZERO, sheet.get_size()).encloses(key[0]) or not key[1].has_area():
                push_error("Invalid attack region on boss %s" % id)
                quit(1)
                return
    for name in ["integral_a","integral_b","gate_a","gate_b","wild_a","wild_b","maker","summit","great_tree","doors","camp_gate","atelier","plans","pilgrim","organic_props_a","organic_props_b","machine_props","machine_props_echo","battle_props"]:
        if not load("res://SpireFrontier/demo/art/finale/"+name+".png") is Texture2D:
            push_error("Missing finale artwork "+name)
            quit(1)
            return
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
