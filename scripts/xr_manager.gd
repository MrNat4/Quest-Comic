extends RefCounted

signal focus_changed(active: bool)
signal recentered

var focused := false
var initialized := false
var awaiting_pose := true

func start(viewport: Viewport) -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr == null or not (xr.is_initialized() or xr.initialize()):
		push_error("OpenXR initialization failed. Check the Android XR export preset.")
		return
	initialized = true
	viewport.use_xr = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	xr.connect("session_focussed", set_focus.bind(true))
	xr.connect("session_visible", set_focus.bind(false))
	xr.connect("session_stopping", set_focus.bind(false))
	xr.connect("pose_recentered", request_recenter)
	focused = true

func request_recenter() -> void:
	awaiting_pose = true

func set_focus(active: bool) -> void:
	focused = active
	focus_changed.emit(active)

func has_pose() -> bool:
	if not initialized or not focused:
		return false
	var head := XRServer.get_tracker("head") as XRPositionalTracker
	if head == null or not head.has_pose("default") or not head.get_pose("default").has_tracking_data:
		return false
	if awaiting_pose:
		awaiting_pose = false
		recentered.emit()
	return true
