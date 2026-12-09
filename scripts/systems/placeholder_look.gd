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

## MVP sprite / tile paths (Godot-native PNGs under assets/).
const TEX_PLAYER := "res://assets/sprites/player.png"
const TEX_FODDER := "res://assets/sprites/enemy_fodder.png"
const TEX_ELITE := "res://assets/sprites/enemy_elite.png"
const TEX_BOSS := "res://assets/sprites/enemy_boss.png"
const TEX_CHAKRA := "res://assets/sprites/chakra_pickup.png"
const TEX_GROUND_CAMPO := "res://assets/tiles/ground_campo.png"
const TEX_GROUND_MIST := "res://assets/tiles/ground_mist.png"
const TEX_GROUND_EMBER := "res://assets/tiles/ground_ember.png"

## Display size vs collision radius (sprites face local -Y / top of PNG).
const PLAYER_SPRITE_RADIUS := 22.0
const FODDER_SPRITE_RADIUS := 16.0
const ELITE_SPRITE_RADIUS := 24.0
const BOSS_SPRITE_RADIUS := 36.0
const CHAKRA_SPRITE_RADIUS := 10.0
const GROUND_TILE_WORLD := 160.0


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
	## Campo is the default; mist/ember are palette variants for other arenas.
	var id := phase_id.to_lower()
	if id.contains("nevoa") or id.contains("mist") or id.contains("zabuza") or id.contains("kirigakure"):
		return TEX_GROUND_MIST
	if id.contains("madara") or id.contains("ember") or id.contains("vulcan") or id.contains("raiz"):
		return TEX_GROUND_EMBER
	return TEX_GROUND_CAMPO


static func ground_texture(phase_id: String = "") -> Texture2D:
	return load_texture(ground_texture_path(phase_id))


static func apply_sprite(sprite: Sprite2D, tex: Texture2D, display_radius: float) -> void:
	## Centered sprite; art faces local -Y so rotation = facing.angle() + PI/2 matches polygons.
	if sprite == null or tex == null:
		return
	sprite.texture = tex
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var longest := maxf(tw, th)
	if longest <= 0.0:
		return
	var scale := (display_radius * 2.0) / longest
	sprite.scale = Vector2(scale, scale)


static func make_unit_sprite(name: String, tex: Texture2D, display_radius: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = name
	apply_sprite(s, tex, display_radius)
	return s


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
