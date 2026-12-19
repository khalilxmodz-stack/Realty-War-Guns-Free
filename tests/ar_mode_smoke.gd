extends SceneTree

func _initialize() -> void:
    call_deferred("_run_ar_tests")

func _run_ar_tests() -> void:
    var world_script := load("res://scripts/combat_world.gd") as GDScript
    if world_script == null:
        push_error("Could not load AR combat world.")
        quit(1)
        return

    var world := world_script.new() as Node3D
    if world == null:
        push_error("Could not instantiate AR combat world.")
        quit(1)
        return

    root.add_child(world)
    await process_frame

    var environment_node := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
    if environment_node == null or environment_node.environment == null:
        push_error("WorldEnvironment was not created.")
        quit(1)
        return

    world.call("set_ar_camera_feed_id", 1)
    if environment_node.environment.background_mode != Environment.BG_CAMERA_FEED:
        push_error("AR camera background mode was not enabled.")
        quit(1)
        return
    if environment_node.environment.background_camera_feed_id != 1:
        push_error("AR camera feed ID was not applied.")
        quit(1)
        return

    world.call("set_ar_range_profile", "OUTDOOR")
    var target := world.get("practice_target") as CharacterBody3D
    if target == null or not is_equal_approx(target.position.z, -11.0):
        push_error("OUTDOOR range profile did not move the practice target to 11 metres.")
        quit(1)
        return

    world.call("set_ar_range_profile", "HOME")
    if not is_equal_approx(target.position.z, -5.0):
        push_error("HOME range profile did not move the practice target to 5 metres.")
        quit(1)
        return

    print("AR configuration tests passed: camera background and HOME/OUTDOOR range profiles.")
    quit(0)
