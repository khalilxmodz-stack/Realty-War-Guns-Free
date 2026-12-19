extends TextureRect

signal feed_ready(feed_id: int)
signal camera_status_changed(message: String)

var active_feed: CameraFeed
var camera_texture: CameraTexture
var chroma_texture: CameraTexture
var startup_finished := false
var first_frame_received := false
var last_configured_datatype := -1
var selected_format_name := ""
var selected_width := 0
var selected_height := 0
var diagnostic_lines := PackedStringArray()

const LOG_PATH := "user://camera_diagnostic.log"
const CAMERA_PERMISSION := "android.permission.CAMERA"
const TARGET_CAMERA_WIDTH := 1920
const TARGET_CAMERA_HEIGHT := 1080
const TARGET_CAMERA_AREA := TARGET_CAMERA_WIDTH * TARGET_CAMERA_HEIGHT
const TARGET_CAMERA_ASPECT := float(TARGET_CAMERA_WIDTH) / float(TARGET_CAMERA_HEIGHT)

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
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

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
            startup_finished = true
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
            _log("Camera feed activation succeeded; waiting for first frame")
            return
        await get_tree().create_timer(0.5).timeout

    startup_finished = true
    _log_error("Camera discovery timed out or no usable camera format was found")
    _set_status("CAMERA ERROR: no usable camera feed")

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

    # Some devices do not report a facing direction. Use the first feed as a fallback.
    if selected_feed == null:
        selected_feed = feeds[0]

    if selected_feed == null:
        return false

    if active_feed != null and active_feed != selected_feed:
        _release_active_feed()

    active_feed = selected_feed
    _log("Selected camera: " + active_feed.get_name() +
        " id=" + str(active_feed.get_id()) +
        " position=" + str(active_feed.get_position()) +
        " datatype(before first frame)=" + str(active_feed.get_datatype()))

    # Godot's Android CameraFeed starts with selected_format = -1.
    # A format MUST be selected before set_active(true), otherwise the native
    # Android Camera2 backend refuses to open the camera.
    if not _select_camera_format(active_feed):
        _set_status("CAMERA ERROR: failed to select camera format")
        return false

    if not active_feed.format_changed.is_connected(_on_camera_format_changed):
        active_feed.format_changed.connect(_on_camera_format_changed)
    if not active_feed.frame_changed.is_connected(_on_camera_frame_changed):
        active_feed.frame_changed.connect(_on_camera_frame_changed)

    _log("Activating selected camera feed")
    active_feed.set_active(true)
    _log("Feed active state after set_active: " + str(active_feed.is_active()))

    if not active_feed.is_active():
        _log_error("CameraFeed.set_active(true) did not activate the feed")
        _disconnect_feed_signals()
        active_feed = null
        return false

    camera_texture = CameraTexture.new()
    camera_texture.camera_feed_id = active_feed.get_id()
    camera_texture.camera_is_active = true
    texture = camera_texture

    last_configured_datatype = -1
    _apply_current_feed_format()
    feed_ready.emit(active_feed.get_id())
    _set_status("CAMERA: waiting for first frame...")
    return true

func _select_camera_format(feed: CameraFeed) -> bool:
    var available_formats: Array = feed.get_formats()
    _log("Camera formats: " + str(available_formats))

    # External feeds are supplied by another library and may not expose a
    # selectable Camera2 output format. Built-in Android CameraFeed formats do.
    if available_formats.is_empty():
        if feed.get_datatype() == CameraFeed.FEED_EXTERNAL:
            _log("External camera feed: no format selection required")
            return true
        _log_error("Camera feed has no available formats")
        return false

    var best_index := -1
    var best_priority := -1
    var best_format_score := 1.0e30
    var best_name := ""
    var best_width := 0
    var best_height := 0

    for index in range(available_formats.size()):
        var format_info: Variant = available_formats[index]
        if not (format_info is Dictionary):
            continue

        var format_name := str(format_info.get("format", ""))
        var width := int(format_info.get("width", 0))
        var height := int(format_info.get("height", 0))
        if width <= 0 or height <= 0:
            continue

        # Aim for true 16:9 1080p when offered. Prefer YUV only as a small
        # tie-breaker so 1080p RGB beats a lower-resolution YUV mode.
        var format_penalty := 0.0
        match format_name:
            "YUV_420_888":
                format_penalty = 0.0
            "RGBA_8888":
                format_penalty = 0.04
            "RGB_888":
                format_penalty = 0.08
            _:
                format_penalty = 0.20

        var area_error := absf(float(width * height - TARGET_CAMERA_AREA)) / float(TARGET_CAMERA_AREA)
        var aspect_error := absf(float(width) / float(height) - TARGET_CAMERA_ASPECT)
        var format_score := area_error + aspect_error * 1.5 + format_penalty
        if format_score < best_format_score:
            best_index = index
            best_format_score = format_score
            best_name = format_name
            best_width = width
            best_height = height

    if best_index < 0:
        _log_error("Camera feed returned no valid width/height format entries")
        return false

    if not feed.set_format(best_index, {}):
        _log_error("CameraFeed.set_format(%d) failed for %s" % [best_index, best_name])
        return false

    selected_format_name = best_name
    selected_width = best_width
    selected_height = best_height
    _log("Selected camera format index=%d name=%s size=%dx%d target=1920x1080" %
        [best_index, selected_format_name, selected_width, selected_height])
    return true

func _apply_current_feed_format() -> void:
    if active_feed == null or camera_texture == null:
        return

    var feed_type: int = active_feed.get_datatype()
    if feed_type == last_configured_datatype:
        return

    last_configured_datatype = feed_type
    _log("Camera feed datatype changed to " + str(feed_type))

    match feed_type:
        CameraFeed.FEED_NOIMAGE:
            _set_status("CAMERA: waiting for image data...")
            return

        CameraFeed.FEED_RGB:
            camera_texture.which_feed = CameraServer.FEED_RGBA_IMAGE
            material = null

        CameraFeed.FEED_YCBCR:
            camera_texture.which_feed = CameraServer.FEED_YCBCR_IMAGE
            var packed_shader := Shader.new()
            packed_shader.code = YCBCR_PACKED_SHADER
            var packed_material := ShaderMaterial.new()
            packed_material.shader = packed_shader
            material = packed_material

        CameraFeed.FEED_YCBCR_SEP:
            camera_texture.which_feed = CameraServer.FEED_Y_IMAGE
            if chroma_texture == null:
                chroma_texture = CameraTexture.new()
                chroma_texture.camera_feed_id = active_feed.get_id()
                chroma_texture.which_feed = CameraServer.FEED_CBCR_IMAGE
                chroma_texture.camera_is_active = true

            var separate_shader := Shader.new()
            separate_shader.code = YCBCR_SEPARATE_SHADER
            var separate_material := ShaderMaterial.new()
            separate_material.shader = separate_shader
            separate_material.set_shader_parameter("chroma_texture", chroma_texture)
            material = separate_material

        CameraFeed.FEED_EXTERNAL:
            # CameraFeed.set_external() stores the native external texture in
            # FEED_YCBCR_IMAGE. The external image is already RGB for display.
            camera_texture.which_feed = CameraServer.FEED_YCBCR_IMAGE
            material = null

        _:
            _log_error("Unsupported camera feed datatype: " + str(feed_type))
            _set_status("CAMERA ERROR: unsupported feed type")

    texture = camera_texture

func _on_camera_format_changed() -> void:
    _apply_current_feed_format()

func _on_camera_frame_changed() -> void:
    if active_feed == null:
        return

    _apply_current_feed_format()
    if not first_frame_received:
        first_frame_received = true
        _log("First camera frame received; selected=" + selected_format_name +
            " size=" + str(selected_width) + "x" + str(selected_height))
        _set_status("CAMERA: LIVE %dx%d" % [selected_width, selected_height])

func _set_status(message: String) -> void:
    camera_status_changed.emit(message)
    # Keep camera diagnostics in the private log, never draw startup/error text over gameplay.
    _log("STATUS: " + message)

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

func _disconnect_feed_signals() -> void:
    if active_feed == null:
        return
    if active_feed.format_changed.is_connected(_on_camera_format_changed):
        active_feed.format_changed.disconnect(_on_camera_format_changed)
    if active_feed.frame_changed.is_connected(_on_camera_frame_changed):
        active_feed.frame_changed.disconnect(_on_camera_frame_changed)

func _release_active_feed() -> void:
    _disconnect_feed_signals()
    if camera_texture != null:
        camera_texture.camera_is_active = false
        camera_texture = null
    if chroma_texture != null:
        chroma_texture.camera_is_active = false
        chroma_texture = null
    if active_feed != null:
        if active_feed.is_active():
            active_feed.set_active(false)
        active_feed = null
    texture = null
    material = null
    last_configured_datatype = -1
    first_frame_received = false

func _exit_tree() -> void:
    _release_active_feed()
    if CameraServer.camera_feeds_updated.is_connected(_on_camera_feeds_updated):
        CameraServer.camera_feeds_updated.disconnect(_on_camera_feeds_updated)
    CameraServer.monitoring_feeds = false
