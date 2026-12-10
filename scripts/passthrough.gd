extends RefCounted
## See-through background (passthrough): in a Quest headset the cameras show
## the player's real room, and the game draws only its panels, desk and parts
## over it. Settings > Play on picks "real" (Real desk, the default) or
## "virtual" (Virtual room). Phase 11 lines the game up on the player's own
## desk in the real room (scripts/desk_anchor.gd, room.gd).
##
## The menu (menu.gd) and the mission room (room.gd) both call use_real_room().
## It only turns passthrough on when the headset can blend (OpenXR alpha
## blend); anywhere else, a laptop or a headset without it, the virtual room
## stays. Needs openxr/extensions/meta/passthrough in project.godot and
## meta_xr_features/passthrough in the Quest export preset.

## The meta the virtual Environment is kept in, to put back.
const KEPT_ENVIRONMENT := "virtual_environment"


## True when this headset can show the real room behind the game.
static func supported(xr: XRInterface) -> bool:
	return xr != null and xr.is_initialized() \
		and xr.get_supported_environment_blend_modes().has(XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND)


## The Background setting ("real" or "virtual") from SaveService.
static func wanted(tree: SceneTree) -> bool:
	var saves := tree.root.get_node_or_null("SaveService")
	return saves == null or saves.setting("background", "real") == "real"


## Shows the real room (`real` true and the headset can) or the virtual one.
## `virtual_only` are the nodes that are the virtual room (walls, floor) and
## hide over the real one. Returns whether the real room is showing.
## `world` may be null (a scene with no WorldEnvironment): the blend mode and
## the nodes still change.
static func use_real_room(real: bool, viewport: Viewport, world: WorldEnvironment, virtual_only: Array) -> bool:
	var xr := XRServer.find_interface("OpenXR")
	var on := real and supported(xr)
	if xr != null and xr.is_initialized() and supported(xr):
		xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND if on else XRInterface.XR_ENV_BLEND_MODE_OPAQUE
	dress(on, viewport, world, virtual_only)
	return on


## The scene side of it, which works without a headset (and so is tested):
## a clear background and the virtual room hidden, or everything as it was.
## The light doesn't change: sky light still lights the room with the sky
## not drawn, as in Qikr's heart lesson.
##
## While the real room shows, world.environment is a copy; code that changes
## the room's look should change the kept one (KEPT_ENVIRONMENT meta).
static func dress(real: bool, viewport: Viewport, world: WorldEnvironment, virtual_only: Array) -> void:
	if world:
		if not world.has_meta(KEPT_ENVIRONMENT):
			world.set_meta(KEPT_ENVIRONMENT, world.environment)
		var virtual: Environment = world.get_meta(KEPT_ENVIRONMENT)
		if real:
			var env: Environment = virtual.duplicate()
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0, 0, 0, 0)
			world.environment = env
		else:
			world.environment = virtual
	viewport.transparent_bg = real
	for node in virtual_only:
		if node is Node3D:
			node.visible = not real
