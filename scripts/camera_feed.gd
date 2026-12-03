extends TextureRect

var active_feed: CameraFeed
var camera_texture: CameraTexture
var chroma_texture: CameraTexture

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

    if OS.has_feature("android"):
        OS.request_permissions()

    CameraServer.camera_feeds_updated.connect(_on_camera_feeds_updated)
    CameraServer.monitoring_feeds = true
    await get_tree().create_timer(1.0).timeout
    _start_back_camera()

func _on_camera_feeds_updated() -> void:
    if active_feed == null:
        _start_back_camera()

func _start_back_camera() -> void:
    var feeds := CameraServer.feeds()
    for feed in feeds:
        if feed.get_position() == CameraFeed.FEED_BACK:
            active_feed = feed
            break

    if active_feed == null:
        return

    active_feed.set_active(true)
    camera_texture = CameraTexture.new()
    camera_texture.camera_feed_id = active_feed.get_id()

    if active_feed.get_datatype() == CameraFeed.FEED_YCBCR_SEP:
        camera_texture.which_feed = CameraServer.FEED_Y_IMAGE
        chroma_texture = CameraTexture.new()
        chroma_texture.camera_feed_id = active_feed.get_id()
        chroma_texture.which_feed = CameraServer.FEED_CBCR_IMAGE

        var camera_material := ShaderMaterial.new()
        var camera_shader := Shader.new()
        camera_shader.code = YCBCR_SEPARATE_SHADER
        camera_material.shader = camera_shader
        camera_material.set_shader_parameter("chroma_texture", chroma_texture)
        material = camera_material
    else:
        camera_texture.which_feed = CameraServer.FEED_RGBA_IMAGE
        material = null

    camera_texture.camera_is_active = true
    texture = camera_texture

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
