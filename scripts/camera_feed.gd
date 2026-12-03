extends TextureRect

var active_feed: CameraFeed
var camera_texture: CameraTexture
var chroma_texture: CameraTexture
var status_label: Label
var startup_finished := false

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
    if OS.has_feature("android"):
        _set_status("CAMERA: requesting permission...")
        OS.request_permissions()

        var permission_wait := 0
        while permission_wait < 30:
            if OS.get_granted_permissions().has(CAMERA_PERMISSION):
                break
            await get_tree().create_timer(0.5).timeout
            permission_wait += 1

        if not OS.get_granted_permissions().has(CAMERA_PERMISSION):
            _set_status("CAMERA ERROR: permission not granted")
            return

    if not CameraServer.camera_feeds_updated.is_connected(_on_camera_feeds_updated):
        CameraServer.camera_feeds_updated.connect(_on_camera_feeds_updated)

    CameraServer.monitoring_feeds = true
    _set_status("CAMERA: searching for rear camera...")

    for attempt in range(40):
        if _try_start_camera():
            startup_finished = true
            return
        await get_tree().create_timer(0.5).timeout

    startup_finished = true
    _set_status("CAMERA ERROR: Android returned no camera feed")

func _on_camera_feeds_updated() -> void:
    if active_feed == null and not startup_finished:
        _try_start_camera()

func _try_start_camera() -> bool:
    var feeds := CameraServer.feeds()
    if feeds.is_empty():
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
    print("CAMERA DEBUG | name=", feed_name, " id=", active_feed.get_id(),
        " position=", feed_position, " datatype=", feed_type,
        " size/format info=", active_feed.get_formats())

    if feed_type == CameraFeed.FEED_EXTERNAL:
        _set_status("CAMERA ERROR: FEED_EXTERNAL (native Android bridge required)")
        push_error("Camera feed '%s' returned FEED_EXTERNAL. A normal CameraTexture/TextureRect path cannot convert this external stream." % feed_name)
        return false

    if feed_type == CameraFeed.FEED_NOIMAGE:
        _set_status("CAMERA ERROR: feed has no image")
        return false

    active_feed.set_active(true)

    camera_texture = CameraTexture.new()
    camera_texture.camera_feed_id = active_feed.get_id()

    if active_feed.get_datatype() == CameraFeed.FEED_YCBCR_SEP:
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
        camera_texture.which_feed = CameraServer.FEED_YCBCR_IMAGE
        var packed_shader := Shader.new()
        packed_shader.code = YCBCR_PACKED_SHADER
        var packed_material := ShaderMaterial.new()
        packed_material.shader = packed_shader
        material = packed_material
    elif feed_type == CameraFeed.FEED_RGB:
        camera_texture.which_feed = CameraServer.FEED_RGBA_IMAGE
        material = null
    else:
        _set_status("CAMERA ERROR: unsupported feed type %d" % feed_type)
        push_error("Unsupported CameraFeed datatype: %d" % feed_type)
        active_feed.set_active(false)
        active_feed = null
        return false

    camera_texture.camera_is_active = true
    if chroma_texture != null:
        chroma_texture.camera_is_active = true
    texture = camera_texture

    _set_status("CAMERA: feed %d active" % active_feed.get_id())
    return true

func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message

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
