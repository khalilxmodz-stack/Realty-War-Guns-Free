extends SceneTree

func _initialize() -> void:
    call_deferred("_run_combat_tests")

func _run_combat_tests() -> void:
    var world_script := load("res://scripts/combat_world.gd") as GDScript
    var network_script := load("res://scripts/network_battle.gd") as GDScript
    if world_script == null or network_script == null:
        push_error("Could not load combat scripts.")
        quit(1)
        return

    var combat_world := world_script.new() as Node3D
    var battle := network_script.new() as Node
    if combat_world == null or battle == null:
        push_error("Could not instantiate combat scripts.")
        quit(1)
        return

    root.add_child(combat_world)
    root.add_child(battle)
    battle.call("set_combat_world", combat_world)

    # Let the physics server register the newly created hitboxes before firing.
    await process_frame
    await physics_frame
    await physics_frame

    var target_hp_before := int(battle.get("practice_target_hp"))
    var target := combat_world.get("practice_target") as CharacterBody3D
    if target == null:
        push_error("Practice target was not created.")
        quit(1)
        return
    var target_z := target.position.z
    var body_direction := Vector3(0.0, -0.54, target_z).normalized()
    battle.set("practice_last_fire_ms", 0)
    var body_accepted := bool(battle.call("_practice_action", "fire", body_direction))
    var target_hp_after_body := int(battle.get("practice_target_hp"))
    if not body_accepted or target_hp_after_body != target_hp_before - 12:
        push_error("Body hit test failed. Before=%d after=%d accepted=%s" % [target_hp_before, target_hp_after_body, body_accepted])
        quit(1)
        return

    var head_direction := Vector3(0.0, 0.15, target_z).normalized()
    battle.set("practice_last_fire_ms", 0)
    var head_accepted := bool(battle.call("_practice_action", "fire", head_direction))
    var target_hp_after_head := int(battle.get("practice_target_hp"))
    if not head_accepted or target_hp_after_head != target_hp_after_body - 30:
        push_error("Head hit test failed. Before=%d after=%d accepted=%s" % [target_hp_after_body, target_hp_after_head, head_accepted])
        quit(1)
        return

    battle.set("practice_last_fire_ms", 0)
    var miss_accepted := bool(battle.call("_practice_action", "fire", Vector3.RIGHT))
    var target_hp_after_miss := int(battle.get("practice_target_hp"))
    if not miss_accepted or target_hp_after_miss != target_hp_after_head:
        push_error("Miss test failed: a miss must consume ammo without damaging the target.")
        quit(1)
        return

    print("Combat hitbox tests passed: body=12 HP, head=30 HP, miss=0 HP.")
    quit(0)
