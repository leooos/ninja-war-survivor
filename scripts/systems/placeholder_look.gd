extends RefCounted
## MVP visual art pack helpers — sprites/tiles under res://assets/ + shared palette.
## Abstract ninja look (no lore copy). Not an Autoload — preload where needed.

const PLAYER_COLOR := Color(0.22, 0.72, 0.95, 1.0)
const PLAYER_ACCENT := Color(0.95, 0.98, 1.0, 0.98)
const PLAYER_SASH := Color(0.95, 0.42, 0.28, 0.95)
const PLAYER_OUTLINE := Color(0.04, 0.12, 0.2, 0.9)
const FODDER_COLOR := Color(0.38, 0.55, 0.34, 1.0)
const FODDER_ACCENT := Color(0.22, 0.32, 0.2, 0.9)
const ELITE_COLOR := Color(0.96, 0.62, 0.16, 1.0)
const ELITE_ACCENT := Color(0.72, 0.28, 0.08, 0.92)
const BOSS_COLOR := Color(0.82, 0.22, 0.32, 1.0)
const BOSS_ACCENT := Color(0.42, 0.08, 0.14, 0.95)
const BOSS_CROWN := Color(0.95, 0.78, 0.35, 0.95)
const SHADOW_COLOR := Color(0.02, 0.03, 0.04, 0.45)
const CHAKRA_COLOR := Color(0.35, 0.88, 1.0, 1.0)
const CHAKRA_CORE := Color(0.85, 0.98, 1.0, 0.95)

## Telegraph (amber danger) vs hazard (cool cyan / forest) — shared readability tokens.
const TELEGRAPH_FILL := Color(1.0, 0.5, 0.04, 0.34)
const TELEGRAPH_EDGE := Color(1.0, 0.94, 0.35, 1.0)
const TELEGRAPH_RIM := Color(0.08, 0.03, 0.0, 0.72)
const TELEGRAPH_SAFE_FILL := Color(0.32, 0.95, 0.42, 0.28)
const TELEGRAPH_SAFE_EDGE := Color(0.78, 1.0, 0.55, 1.0)
const HIT_FLASH_FILL := Color(0.98, 0.1, 0.08, 0.65)
const HAZARD_TRAP_FILL := Color(0.08, 0.48, 1.0, 0.52)
const HAZARD_TRAP_EDGE := Color(0.55, 0.92, 1.0, 0.98)
const HAZARD_FOREST_FILL := Color(0.16, 0.4, 0.1, 0.5)
const HAZARD_FOREST_EDGE := Color(0.45, 0.85, 0.25, 0.75)
const HAZARD_SAFE_EDGE := Color(0.78, 1.0, 0.5, 1.0)

## Animated Godot pixel pack (frames under assets/sprites/, tiles, optional sheets).
const TEX_PLAYER := "res://assets/sprites/player/player_idle_00.png"
const TEX_FODDER := "res://assets/sprites/enemies/fodder_idle_00.png"
const TEX_ELITE := "res://assets/sprites/enemies/elite_idle_00.png"
const TEX_BOSS := "res://assets/sprites/enemies/boss_generic_idle_00.png"
const TEX_BOSS_MIST := "res://assets/sprites/bosses/boss_mist_idle_00.png"
const TEX_BOSS_MASK := "res://assets/sprites/bosses/boss_mask_idle_00.png"
const TEX_BOSS_ROOTED := "res://assets/sprites/bosses/boss_rooted_idle_00.png"
const TEX_BOSS_MADARA := "res://assets/sprites/bosses/boss_madara_idle_00.png"
const TEX_BOSS_MADARA_DIVINA := "res://assets/sprites/bosses/boss_madara_divina_idle_00.png"
const TEX_CHAKRA := "res://assets/sprites/pickups/chakra_00.png"
const TEX_CLONE := "res://assets/sprites/summon/clone_idle_00.png"
const TEX_GROUND_CAMPO := "res://assets/tiles/ground_campo.png"
const TEX_GROUND_MIST := "res://assets/tiles/ground_mist.png"
const TEX_GROUND_EMBER := "res://assets/tiles/ground_ember.png"
const TEX_GROUND_WOOD := "res://assets/tiles/ground_wood.png"
const TEX_FX_HIT := "res://assets/sprites/fx/hit_spark_00.png"
const TEX_FX_SLASH := "res://assets/sprites/fx/slash_arc_00.png"
const TEX_FX_AURA := "res://assets/sprites/fx/aura_ring_00.png"
const TEX_FX_HEAL := "res://assets/sprites/fx/heal_pulse_00.png"
const TEX_FX_POOF := "res://assets/sprites/fx/summon_poof_00.png"
const TEX_FX_BARRIER := "res://assets/sprites/fx/barrier_wall.png"
const TEX_TELEGRAPH_CIRCLE := "res://assets/sprites/fx/telegraph_circle.png"
const TEX_TELEGRAPH_CONE := "res://assets/sprites/fx/telegraph_cone.png"
const TEX_TELEGRAPH_LINE := "res://assets/sprites/fx/telegraph_line.png"
const MANIFEST_PATH := "res://assets/sprite_pack_manifest.json"

## Display size vs collision radius. Pack faces +Y (down); flip_h for left/right.
const PLAYER_SPRITE_RADIUS := 22.0
const FODDER_SPRITE_RADIUS := 16.0
const ELITE_SPRITE_RADIUS := 24.0
const BOSS_SPRITE_RADIUS := 36.0
const CHAKRA_SPRITE_RADIUS := 10.0
const GROUND_TILE_WORLD := 160.0

## Pivot offsets (centered=true): feet sit near node origin.
const OFFSET_48 := Vector2(0.0, -22.0)
const OFFSET_64 := Vector2(0.0, -29.0)
const OFFSET_96 := Vector2(0.0, -44.0)

## Cached SpriteFrames keyed by art id (player / fodder / boss_mist / …).
static var _frames_cache: Dictionary = {}
static var _manifest_cache: Dictionary = {}


static func role_color(role: String) -> Color:
	match role:
		"elite":
			return ELITE_COLOR
		"boss":
			return BOSS_COLOR
		_:
			return FODDER_COLOR


static func role_outline(role: String) -> Color:
	match role:
		"elite":
			return Color(0.25, 0.1, 0.02, 0.92)
		"boss":
			return Color(0.12, 0.02, 0.04, 0.95)
		_:
			return Color(0.06, 0.1, 0.05, 0.88)


static func role_scale(role: String) -> float:
	match role:
		"elite":
			return 1.55
		"boss":
			return 2.35
		_:
			return 1.0


static func role_sprite_radius(role: String) -> float:
	match role:
		"elite":
			return ELITE_SPRITE_RADIUS
		"boss":
			return BOSS_SPRITE_RADIUS
		_:
			return FODDER_SPRITE_RADIUS


static func role_texture_path(role: String) -> String:
	match role:
		"elite":
			return TEX_ELITE
		"boss":
			return TEX_BOSS
		_:
			return TEX_FODDER


static func boss_art_key(enemy_id: String) -> String:
	## MVP boss id → pack sheet family. Madara uses concept-adapted boss_madara frames.
	match str(enemy_id):
		"zabuza":
			return "boss_mist"
		"obito_mascarado":
			return "boss_mask"
		"madara":
			return "boss_madara"
		_:
			return "boss_generic"


static func boss_phase_art_key(enemy_id: String, phase_id: String = "") -> String:
	## Madara divina phase swaps to Six-Paths concept frames.
	if str(enemy_id) == "madara" and str(phase_id) == "divina":
		return "boss_madara_divina"
	return boss_art_key(enemy_id)


static func boss_texture_path(enemy_id: String) -> String:
	match boss_art_key(enemy_id):
		"boss_mist":
			return TEX_BOSS_MIST
		"boss_mask":
			return TEX_BOSS_MASK
		"boss_madara":
			return TEX_BOSS_MADARA
		"boss_rooted":
			return TEX_BOSS_ROOTED
		_:
			return TEX_BOSS


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		return tex
	return null


static func player_texture() -> Texture2D:
	return load_texture(TEX_PLAYER)


static func enemy_texture(role: String) -> Texture2D:
	return load_texture(role_texture_path(role))


static func chakra_texture() -> Texture2D:
	return load_texture(TEX_CHAKRA)


static func ground_texture_path(phase_id: String = "") -> String:
	## Campo default; mist for Edo/ruins; wood for Raízes; ember for Madara climax.
	var id := phase_id.to_lower()
	if id.contains("nevoa") or id.contains("mist") or id.contains("zabuza") \
			or id.contains("kirigakure") or id.contains("ruinas") or id.contains("edo"):
		return TEX_GROUND_MIST
	if id.contains("raiz") or id.contains("wood") or id.contains("jukai") or id.contains("arvore"):
		return TEX_GROUND_WOOD
	if id.contains("madara") or id.contains("ember") or id.contains("vulcan"):
		return TEX_GROUND_EMBER
	return TEX_GROUND_CAMPO


static func ground_texture(phase_id: String = "") -> Texture2D:
	return load_texture(ground_texture_path(phase_id))


static func pivot_offset_for_size(frame_w: int) -> Vector2:
	if frame_w >= 96:
		return OFFSET_96
	if frame_w >= 64:
		return OFFSET_64
	if frame_w >= 48:
		return OFFSET_48
	return Vector2.ZERO


static func _manifest() -> Dictionary:
	if not _manifest_cache.is_empty():
		return _manifest_cache
	if FileAccess.file_exists(MANIFEST_PATH):
		var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				_manifest_cache = parsed
	return _manifest_cache


static func _anim_meta(anim_id: String) -> Dictionary:
	## Look up fps/loop/frame_size from pack manifest; sensible defaults otherwise.
	var man := _manifest()
	var anims: Array = man.get("animations", [])
	for entry in anims:
		if str(entry.get("animation", "")) == anim_id:
			return entry
	return {}


static func _frame_path(folder: String, prefix: String, anim: String, index: int) -> String:
	if prefix == "chakra":
		return "%s/chakra_%02d.png" % [folder, index]
	return "%s/%s_%s_%02d.png" % [folder, prefix, anim, index]


static func _load_anim_frames(folder: String, prefix: String, anim: String, count: int) -> Array:
	var out: Array = []
	for i in count:
		var path := _frame_path(folder, prefix, anim, i)
		var tex := load_texture(path)
		if tex != null:
			out.append(tex)
	return out


static func build_sprite_frames(art_key: String) -> SpriteFrames:
	## art_key: player | clone | fodder | elite | boss_* | chakra | fx_*
	if _frames_cache.has(art_key):
		return _frames_cache[art_key]
	var sf := SpriteFrames.new()
	# Drop default "default" if present so smoke only sees pack anims.
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var spec := _art_spec(art_key)
	var folder: String = spec.get("folder", "")
	var prefix: String = spec.get("prefix", art_key)
	var anims: Dictionary = spec.get("anims", {})
	for anim_name in anims.keys():
		var count: int = int(anims[anim_name])
		var manifest_id := "%s_%s" % [prefix, anim_name] if prefix != "chakra" else "chakra"
		if prefix.begins_with("fx") or art_key.begins_with("fx_"):
			manifest_id = str(spec.get("manifest_prefix", prefix))
			if anim_name != "play":
				manifest_id = "%s" % prefix
		var meta := _anim_meta(manifest_id if prefix != "chakra" else "chakra")
		if meta.is_empty() and prefix.begins_with("boss"):
			meta = _anim_meta("%s_%s" % [prefix, anim_name])
		var frames := _load_anim_frames(folder, prefix, anim_name if prefix != "chakra" else "", count)
		if prefix == "chakra":
			frames = _load_anim_frames(folder, "chakra", "", count)
		if frames.is_empty():
			continue
		var anim := StringName(anim_name)
		sf.add_animation(anim)
		var fps := float(meta.get("fps", 8))
		# Idle/walk/pulse always loop in-game even if a sheet meta says otherwise.
		var loop: bool = (str(anim_name) in ["idle", "walk", "pulse"]) or bool(meta.get("loop", false))
		sf.set_animation_speed(anim, fps)
		sf.set_animation_loop(anim, loop)
		for tex in frames:
			sf.add_frame(anim, tex)
	_frames_cache[art_key] = sf
	return sf


static func build_fx_frames(fx_id: String) -> SpriteFrames:
	## fx_id: hit_spark | slash_arc | aura_ring | heal_pulse | summon_poof
	var key := "fx_%s" % fx_id
	if _frames_cache.has(key):
		return _frames_cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var folder := "res://assets/sprites/fx"
	var meta := _anim_meta(fx_id)
	var count := int(meta.get("frame_count", 4))
	var frames: Array = []
	for i in count:
		var tex := load_texture("%s/%s_%02d.png" % [folder, fx_id, i])
		if tex != null:
			frames.append(tex)
	if frames.is_empty():
		_frames_cache[key] = sf
		return sf
	sf.add_animation(&"play")
	sf.set_animation_speed(&"play", float(meta.get("fps", 12)))
	# Aura ring loops under continuous fields; one-shots stay non-looping.
	sf.set_animation_loop(&"play", fx_id == "aura_ring")
	for tex in frames:
		sf.add_frame(&"play", tex)
	_frames_cache[key] = sf
	return sf


static func _art_spec(art_key: String) -> Dictionary:
	match art_key:
		"player":
			return {
				"folder": "res://assets/sprites/player",
				"prefix": "player",
				"anims": {"idle": 4, "walk": 4, "dash": 3, "cast": 4, "hurt": 2},
				"size": 64,
			}
		"clone":
			return {
				"folder": "res://assets/sprites/summon",
				"prefix": "clone",
				"anims": {"idle": 4, "walk": 4},
				"size": 64,
			}
		"fodder":
			return {
				"folder": "res://assets/sprites/enemies",
				"prefix": "fodder",
				"anims": {"idle": 4, "walk": 4, "attack": 3, "death": 3},
				"size": 48,
			}
		"elite":
			return {
				"folder": "res://assets/sprites/enemies",
				"prefix": "elite",
				"anims": {"idle": 4, "walk": 4, "attack": 4, "death": 3},
				"size": 64,
			}
		"chakra":
			return {
				"folder": "res://assets/sprites/pickups",
				"prefix": "chakra",
				"anims": {"pulse": 4},
				"size": 32,
			}
		"boss_mist", "boss_mask", "boss_rooted", "boss_madara", "boss_madara_divina":
			return {
				"folder": "res://assets/sprites/bosses",
				"prefix": art_key,
				"anims": {"idle": 4, "walk": 4, "attack": 4, "special": 4, "death": 4},
				"size": 96,
			}
		"boss_generic":
			# Pack stores Dream Guardian under enemies/ (not bosses/).
			return {
				"folder": "res://assets/sprites/enemies",
				"prefix": "boss_generic",
				"anims": {"idle": 4, "walk": 4, "attack": 4, "special": 4, "death": 4},
				"size": 96,
			}
		_:
			return {}


static func art_key_for_enemy(role: String, enemy_id: String = "") -> String:
	match role:
		"elite":
			return "elite"
		"boss":
			return boss_art_key(enemy_id)
		_:
			return "fodder"


static func frame_size_for_art(art_key: String) -> int:
	return int(_art_spec(art_key).get("size", 64))


static func apply_sprite(sprite: Sprite2D, tex: Texture2D, display_radius: float) -> void:
	## Legacy static sprite helper (still used as texture fallback).
	if sprite == null or tex == null:
		return
	sprite.texture = tex
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var longest := maxf(tw, th)
	if longest <= 0.0:
		return
	var scale := (display_radius * 2.0) / longest
	sprite.scale = Vector2(scale, scale)
	sprite.offset = pivot_offset_for_size(int(tw))


static func apply_animated_sprite(
	sprite: AnimatedSprite2D,
	frames: SpriteFrames,
	frame_size: int,
	display_radius: float,
	start_anim: StringName = &"idle"
) -> void:
	if sprite == null or frames == null:
		return
	sprite.sprite_frames = frames
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = pivot_offset_for_size(frame_size)
	var longest := float(frame_size)
	if longest <= 0.0:
		return
	var scale := (display_radius * 2.0) / longest
	sprite.scale = Vector2(scale, scale)
	if frames.has_animation(start_anim):
		sprite.play(start_anim)
	elif frames.get_animation_names().size() > 0:
		sprite.play(frames.get_animation_names()[0])


static func play_anim(sprite: AnimatedSprite2D, anim: StringName, fallback: StringName = &"idle") -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var sf := sprite.sprite_frames
	var target := anim
	if not sf.has_animation(target):
		target = fallback
	if not sf.has_animation(target):
		return
	if sprite.animation == target:
		if sprite.is_playing():
			return
		# Keep last frame of a finished one-shot until state requests another anim.
		if not sf.get_animation_loop(target):
			return
	sprite.play(target)


static func make_unit_sprite(name: String, tex: Texture2D, display_radius: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = name
	apply_sprite(s, tex, display_radius)
	return s


static func make_animated_body(name: String, art_key: String, display_radius: float) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.name = name
	var spec := _art_spec(art_key)
	var frames := build_sprite_frames(art_key)
	var size := int(spec.get("size", 64))
	var start := &"idle"
	if art_key == "chakra":
		start = &"pulse"
	apply_animated_sprite(s, frames, size, display_radius, start)
	return s


static func sync_flip_h(sprite: CanvasItem, facing: Vector2) -> void:
	## Pack faces +Y; mirror for left/right without rotating upright pixel art.
	if sprite == null:
		return
	if sprite is AnimatedSprite2D:
		(sprite as AnimatedSprite2D).flip_h = facing.x < -0.05
	elif sprite is Sprite2D:
		(sprite as Sprite2D).flip_h = facing.x < -0.05


static func player_silhouette(radius: float) -> PackedVector2Array:
	## Hooded runner facing +Y (rotate with facing.angle() + PI/2). Kept for summons/outlines.
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.42),
		Vector2(r * 0.28, -r * 1.18),
		Vector2(r * 0.48, -r * 0.78),
		Vector2(r * 0.78, -r * 0.22),
		Vector2(r * 0.62, r * 0.28),
		Vector2(r * 0.48, r * 0.72),
		Vector2(r * 0.22, r * 1.12),
		Vector2(0.0, r * 0.78),
		Vector2(-r * 0.22, r * 1.12),
		Vector2(-r * 0.48, r * 0.72),
		Vector2(-r * 0.62, r * 0.28),
		Vector2(-r * 0.78, -r * 0.22),
		Vector2(-r * 0.48, -r * 0.78),
		Vector2(-r * 0.28, -r * 1.18),
	])


static func player_visor(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.32, -r * 0.82),
		Vector2(r * 0.32, -r * 0.82),
		Vector2(r * 0.26, -r * 0.52),
		Vector2(-r * 0.26, -r * 0.52),
	])


static func player_sash(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.55, r * 0.05),
		Vector2(r * 0.55, r * 0.05),
		Vector2(r * 0.48, r * 0.28),
		Vector2(-r * 0.48, r * 0.28),
	])


static func fodder_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.22),
		Vector2(r * 0.38, -r * 0.85),
		Vector2(r * 0.62, -r * 0.2),
		Vector2(r * 0.72, r * 0.45),
		Vector2(r * 0.28, r * 0.95),
		Vector2(0.0, r * 0.72),
		Vector2(-r * 0.28, r * 0.95),
		Vector2(-r * 0.72, r * 0.45),
		Vector2(-r * 0.62, -r * 0.2),
		Vector2(-r * 0.38, -r * 0.85),
	])


static func fodder_mask(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.28, -r * 0.72),
		Vector2(r * 0.28, -r * 0.72),
		Vector2(r * 0.22, -r * 0.42),
		Vector2(-r * 0.22, -r * 0.42),
	])


static func elite_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.55),
		Vector2(r * 0.22, -r * 1.2),
		Vector2(r * 0.55, -r * 0.95),
		Vector2(r * 1.05, -r * 0.55),
		Vector2(r * 0.85, r * 0.05),
		Vector2(r * 0.7, r * 0.55),
		Vector2(r * 0.42, r * 0.95),
		Vector2(0.0, r * 0.7),
		Vector2(-r * 0.42, r * 0.95),
		Vector2(-r * 0.7, r * 0.55),
		Vector2(-r * 0.85, r * 0.05),
		Vector2(-r * 1.05, -r * 0.55),
		Vector2(-r * 0.55, -r * 0.95),
		Vector2(-r * 0.22, -r * 1.2),
	])


static func elite_crest(radius: float) -> PackedVector2Array:
	## Wide shoulder blades — elite reads wider than fodder at a glance.
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 1.15, -r * 0.35),
		Vector2(-r * 0.35, -r * 0.55),
		Vector2(r * 0.35, -r * 0.55),
		Vector2(r * 1.15, -r * 0.35),
		Vector2(r * 0.85, r * 0.15),
		Vector2(r * 0.25, r * 0.05),
		Vector2(-r * 0.25, r * 0.05),
		Vector2(-r * 0.85, r * 0.15),
	])


static func boss_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.62),
		Vector2(r * 0.22, -r * 1.35),
		Vector2(r * 0.55, -r * 1.05),
		Vector2(r * 0.95, -r * 0.75),
		Vector2(r * 1.22, -r * 0.15),
		Vector2(r * 0.95, r * 0.35),
		Vector2(r * 0.65, r * 0.85),
		Vector2(r * 0.28, r * 1.15),
		Vector2(0.0, r * 0.82),
		Vector2(-r * 0.28, r * 1.15),
		Vector2(-r * 0.65, r * 0.85),
		Vector2(-r * 0.95, r * 0.35),
		Vector2(-r * 1.22, -r * 0.15),
		Vector2(-r * 0.95, -r * 0.75),
		Vector2(-r * 0.55, -r * 1.05),
		Vector2(-r * 0.22, -r * 1.35),
	])


static func boss_cape(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.65, -r * 0.25),
		Vector2(r * 0.65, -r * 0.25),
		Vector2(r * 1.15, r * 0.75),
		Vector2(r * 0.55, r * 1.25),
		Vector2(0.0, r * 1.45),
		Vector2(-r * 0.55, r * 1.25),
		Vector2(-r * 1.15, r * 0.75),
	])


static func boss_crown(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.45, -r * 1.35),
		Vector2(-r * 0.2, -r * 1.7),
		Vector2(0.0, -r * 1.42),
		Vector2(r * 0.2, -r * 1.7),
		Vector2(r * 0.45, -r * 1.35),
		Vector2(r * 0.28, -r * 1.15),
		Vector2(-r * 0.28, -r * 1.15),
	])


static func silhouette_for_role(role: String, radius: float) -> PackedVector2Array:
	match role:
		"elite":
			return elite_silhouette(radius)
		"boss":
			return boss_silhouette(radius)
		_:
			return fodder_silhouette(radius)


static func shadow_disc(radius: float, steps: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rx := radius * 1.05
	var ry := radius * 0.45
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		out.append(Vector2(cos(ang) * rx, sin(ang) * ry + radius * 0.55))
	return out


static func circle_poly(radius: float, steps: int = 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps:
		var ang := TAU * float(i) / float(steps)
		out.append(Vector2(cos(ang), sin(ang)) * radius)
	return out


static func chakra_pickup(radius: float) -> PackedVector2Array:
	## Hex-crystal fallback if texture missing.
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.25),
		Vector2(r * 0.85, -r * 0.45),
		Vector2(r * 0.85, r * 0.45),
		Vector2(0.0, r * 1.25),
		Vector2(-r * 0.85, r * 0.45),
		Vector2(-r * 0.85, -r * 0.45),
	])


static func chakra_core(radius: float) -> PackedVector2Array:
	var r := radius * 0.45
	return PackedVector2Array([
		Vector2(0.0, -r),
		Vector2(r * 0.75, 0.0),
		Vector2(0.0, r),
		Vector2(-r * 0.75, 0.0),
	])


static func outline_from_poly(poly: PackedVector2Array) -> PackedVector2Array:
	## Closed outline points for Line2D (copy + close).
	if poly.is_empty():
		return poly
	var out := PackedVector2Array()
	out.append_array(poly)
	out.append(poly[0])
	return out


static func telegraph_fill(pulse: float, safe: bool = false) -> Color:
	if safe:
		var c := TELEGRAPH_SAFE_FILL
		c.a = 0.18 + 0.24 * pulse
		return c
	var c2 := TELEGRAPH_FILL
	c2.a = 0.26 + 0.34 * pulse
	return c2


static func hazard_trap_fill(fade: float, pulse: float) -> Color:
	var c := HAZARD_TRAP_FILL
	c.a = (0.28 + 0.34 * fade) * pulse
	return c


static func hazard_forest_fill(fade: float) -> Color:
	var c := HAZARD_FOREST_FILL
	c.a = 0.26 + 0.34 * fade
	return c


static func spawn_slash_fx(parent: Node, at: Vector2, aim: Vector2 = Vector2.RIGHT, scale_mul: float = 1.0) -> void:
	## One-shot slash_arc at a world position (melee/arc resolve + AutoCast helpers).
	if parent == null:
		return
	var frames := build_fx_frames("slash_arc")
	if frames == null or not frames.has_animation(&"play"):
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = frames
	fx.centered = true
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = 12
	fx.scale = Vector2(scale_mul, scale_mul)
	var dir := aim if aim.length_squared() > 0.0001 else Vector2.RIGHT
	fx.rotation = dir.angle()
	parent.add_child(fx)
	fx.global_position = at
	fx.play(&"play")
	fx.animation_finished.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	, CONNECT_ONE_SHOT)
