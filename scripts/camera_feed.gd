extends TextureRect

var active_feed: CameraFeed
var camera_texture: CameraTexture

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if OS.has_feature("android"):
		OS.request_permissions()
	CameraServer.monitoring_feeds = true
	await get_tree().create_timer(1.0).timeout
	_start_back_camera()

func _start_back_camera() -> void:
	var feeds := CameraServer.feeds()
	for feed in feeds:
		if feed.get_position() == CameraFeed.FEED_BACK:
			active_feed = feed
			break
	if active_feed == null and not feeds.is_empty():
		active_feed = feeds[0]
	if active_feed == null:
		return
	camera_texture = CameraTexture.new()
	camera_texture.camera_feed_id = active_feed.get_id()
	camera_texture.camera_is_active = true
	texture = camera_texture

func _exit_tree() -> void:
	if camera_texture != null:
		camera_texture.camera_is_active = false
	if active_feed != null:
		active_feed.set_active(false)
	CameraServer.monitoring_feeds = false
