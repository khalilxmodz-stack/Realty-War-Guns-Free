extends TextureRect

var active_feed: CameraFeed
var camera_texture: CameraTexture
var chroma_texture: CameraTexture
var status_label: Label
var startup_finished := false
var diagnostic_lines := PackedStringArray()
const LOG_PATH := "user://camera_diagnostic.log"

const CAMERA_PERMISSION := "android.permission.CAMERA"

const YCBCR_PACKED_SHADER := """
shader_type canvas_item;

void fragment() {
    vec3 ycbcr = texture(TEXTURE, UV).rgb;
    float y = ycbcr.r;
    float cb = ycbcr.g - 0.5;
    float cr = ycbcr.b - 0.5;
    vec3 rgb = vec3(
        y + 1.402 * cr,
        y - 0.344136 * cb - 0.714136 * cr,
        y + 1.772 * cb
    );
    COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), 1.0);
}
"""

const YCBCR_SEPARATE_SHADER := """
shader_type canvas_item;
uniform sampler2D chroma_texture : filter_linear;

void fragment() {
    float y = texture(TEXTURE, UV).r;
    vec2 cbcr = texture(chroma_texture, UV).rg;
    float cb = cbcr.x - 0.5;
    float cr = cbcr.y - 0.5;
    vec3 rgb = vec3(
        y + 1.402 * cr,
        y - 0.344136 * cb - 0.714136 * cr,
        y + 1.772 * cb
    );
    COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), 1.0);
}
"""

func _ready() -> void:
    _log("========== CAMERA DIAGNOSTIC START ==========")
    _log("Timestamp: " + Time.get_datetime_string_from_system(true))
    _log("Godot: " + str(Engine.get_version_info()))
    _log("OS: " + OS.get_name() + " | Model: " + OS.get_model_name() + " | Version: " + OS.get_version())
    _log("Feature tags: " + str(OS.get_name()))
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

    status_label = Label.new()
    status_label.text = "CAMERA: starting..."
    status_label.position = Vector2(18, 160)
    status_label.add_theme_font_size_override("font_size", 16)
    status_label.add_theme_color_override("font_color", Color("ffffff"))
    status_label.add_theme_color_override("font_shadow_color", Color("000000"))
    status_label.add_theme_constant_override("shadow_offset_x", 2)
    status_label.add_theme_constant_override("shadow_offset_y", 2)
    status_label.z_index = 100
    add_child(status_label)

    call_deferred("_initialize_camera")

func _initialize_camera() -> void:
    _log("Camera initialization started")
    _log("Android feature: " + str(OS.has_feature("android")))
    if OS.has_feature("android"):
        _set_status("CAMERA: requesting permission...")
        _log("Permissions before request: " + str(OS.get_granted_permissions()))
        OS.request_permissions()
        _log("Camera permission request issued")

        var permission_wait := 0
        while permission_wait < 30:
            if OS.get_granted_permissions().has(CAMERA_PERMISSION):
                break
            await get_tree().create_timer(0.5).timeout
            permission_wait += 1

        _log("Permissions after wait: " + str(OS.get_granted_permissions()))
        if not OS.get_granted_permissions().has(CAMERA_PERMISSION):
            _log_error("CAMERA PERMISSION NOT GRANTED")
            _set_status("CAMERA ERROR: permission not granted")
            return
        _log("Camera permission granted")

    if not CameraServer.camera_feeds_updated.is_connected(_on_camera_feeds_updated):
        CameraServer.camera_feeds_updated.connect(_on_camera_feeds_updated)

    _log("CameraServer monitoring before: " + str(CameraServer.monitoring_feeds))
    CameraServer.monitoring_feeds = true
    _log("CameraServer monitoring enabled; initial feeds count: " + str(CameraServer.feeds().size()))
    _set_status("CAMERA: searching for rear camera...")

    for attempt in range(40):
        _log("Discovery attempt " + str(attempt + 1) + "; feeds=" + str(CameraServer.feeds().size()))
        if _try_start_camera():
            startup_finished = true
            _log("Camera feed startup returned SUCCESS")
            return
        await get_tree().create_timer(0.5).timeout

    startup_finished = true
    _log_error("Camera discovery timed out after 40 attempts")
    _set_status("CAMERA ERROR: Android returned no camera feed")

func _on_camera_feeds_updated() -> void:
    if active_feed == null and not startup_finished:
        _try_start_camera()

func _try_start_camera() -> bool:
    var feeds := CameraServer.feeds()
    _log("CameraServer.feeds() count=" + str(feeds.size()))
    if feeds.is_empty():
        _log("No camera feeds currently available")
        return false

    var selected_feed: CameraFeed = null
    for feed in feeds:
        if feed.get_position() == CameraFeed.FEED_BACK:
            selected_feed = feed
            break

    # Some Android camera providers report an unspecified camera position.
    # If no rear-facing flag is supplied, use the first available feed.
    if selected_feed == null:
        selected_feed = feeds[0]

    if selected_feed == null:
        return false

    active_feed = selected_feed
    var feed_type: int = active_feed.get_datatype()
    var feed_name: String = active_feed.get_name()
    var feed_position: int = active_feed.get_position()
    _log("SELECTED FEED name=" + feed_name + " id=" + str(active_feed.get_id()) +
        " position=" + str(feed_position) + " datatype=" + str(feed_type) +
        " formats=" + str(active_feed.get_formats()))
    _log("FEED_EXTERNAL numeric check (4): " + str(feed_type == 4))

    if feed_type == 4:
        _log_error("FEED_EXTERNAL detected (datatype=4); requires native external texture integration")
        _set_status("CAMERA ERROR: FEED_EXTERNAL (native Android bridge required)")
        push_error("Camera feed '%s' returned FEED_EXTERNAL. A normal CameraTexture/TextureRect path cannot convert this external stream." % feed_name)
        return false

    if feed_type == CameraFeed.FEED_NOIMAGE:
        _log_error("FEED_NOIMAGE detected")
        _set_status("CAMERA ERROR: feed has no image")
        return false

    _log("Activating selected camera feed")
    active_feed.set_active(true)
    _log("Feed active state after set_active: " + str(active_feed.is_active()))

    camera_texture = CameraTexture.new()
    camera_texture.camera_feed_id = active_feed.get_id()

    _log("Configuring texture for datatype=" + str(feed_type))
    if active_feed.get_datatype() == CameraFeed.FEED_YCBCR_SEP:
        _log("Texture branch: FEED_YCBCR_SEP")
        camera_texture.which_feed = CameraServer.FEED_Y_IMAGE
        chroma_texture = CameraTexture.new()
        chroma_texture.camera_feed_id = active_feed.get_id()
        chroma_texture.which_feed = CameraServer.FEED_CBCR_IMAGE

        var camera_shader := Shader.new()
        camera_shader.code = YCBCR_SEPARATE_SHADER
        var camera_material := ShaderMaterial.new()
        camera_material.shader = camera_shader
        camera_material.set_shader_parameter("chroma_texture", chroma_texture)
        material = camera_material
    elif active_feed.get_datatype() == CameraFeed.FEED_YCBCR:
        _log("Texture branch: FEED_YCBCR")
        camera_texture.which_feed = CameraServer.FEED_YCBCR_IMAGE
        var packed_shader := Shader.new()
        packed_shader.code = YCBCR_PACKED_SHADER
        var packed_material := ShaderMaterial.new()
        packed_material.shader = packed_shader
        material = packed_material
    elif feed_type == CameraFeed.FEED_RGB:
        _log("Texture branch: FEED_RGB")
        camera_texture.which_feed = CameraServer.FEED_RGBA_IMAGE
        material = null
    else:
        _log_error("Unsupported feed datatype=" + str(feed_type))
        _set_status("CAMERA ERROR: unsupported feed type %d" % feed_type)
        push_error("Unsupported CameraFeed datatype: %d" % feed_type)
        active_feed.set_active(false)
        active_feed = null
        return false

    camera_texture.camera_is_active = true
    if chroma_texture != null:
        chroma_texture.camera_is_active = true
    texture = camera_texture
    _log("CameraTexture created; texture assigned; feed id=" + str(camera_texture.camera_feed_id))
    _log("CameraTexture active=" + str(camera_texture.camera_is_active) +
        " chroma active=" + str(chroma_texture.camera_is_active if chroma_texture != null else "N/A"))

    _set_status("CAMERA: feed %d active" % active_feed.get_id())
    return true

func _set_status(message: String) -> void:
    _log("STATUS: " + message)
    if is_instance_valid(status_label):
        status_label.text = message

func _log(message: String) -> void:
    var line := "[" + Time.get_datetime_string_from_system(true) + "] " + message
    diagnostic_lines.append(line)
    print(line)
    _write_log_file()

func _log_error(message: String) -> void:
    _log("ERROR: " + message)
    push_error(message)

func _write_log_file() -> void:
    var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Could not write camera diagnostic log. Error: " + str(FileAccess.get_open_error()))
        return
    file.store_string("\n".join(diagnostic_lines) + "\n")
    file.close()

func get_diagnostic_log() -> String:
    return "\n".join(diagnostic_lines)

func get_diagnostic_log_path() -> String:
    return ProjectSettings.globalize_path(LOG_PATH)

func _exit_tree() -> void:
    if camera_texture != null:
        camera_texture.camera_is_active = false
    if chroma_texture != null:
        chroma_texture.camera_is_active = false
    if active_feed != null:
        active_feed.set_active(false)
    if CameraServer.camera_feeds_updated.is_connected(_on_camera_feeds_updated):
        CameraServer.camera_feeds_updated.disconnect(_on_camera_feeds_updated)
    CameraServer.monitoring_feeds = false
