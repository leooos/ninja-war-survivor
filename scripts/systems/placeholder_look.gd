extends RefCounted
## Shared procedural silhouette + palette helpers (placeholder art, not final pack).
## Abstract ninja silhouettes — no lore copy, no Autoload. Preload where needed.

const PLAYER_COLOR := Color(0.28, 0.78, 0.98, 1.0)
const PLAYER_ACCENT := Color(0.92, 0.96, 1.0, 0.95)
const FODDER_COLOR := Color(0.42, 0.58, 0.38, 1.0)
const ELITE_COLOR := Color(0.93, 0.68, 0.22, 1.0)
const BOSS_COLOR := Color(0.78, 0.28, 0.36, 1.0)
const BOSS_ACCENT := Color(0.55, 0.12, 0.18, 1.0)


static func role_color(role: String) -> Color:
	match role:
		"elite":
			return ELITE_COLOR
		"boss":
			return BOSS_COLOR
		_:
			return FODDER_COLOR


static func role_scale(role: String) -> float:
	match role:
		"elite":
			return 1.55
		"boss":
			return 2.35
		_:
			return 1.0


static func player_silhouette(radius: float) -> PackedVector2Array:
	## Hooded runner facing +Y (rotate with facing.angle() + PI/2).
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.35),
		Vector2(r * 0.42, -r * 0.85),
		Vector2(r * 0.72, -r * 0.15),
		Vector2(r * 0.55, r * 0.55),
		Vector2(r * 0.22, r * 1.05),
		Vector2(0.0, r * 0.72),
		Vector2(-r * 0.22, r * 1.05),
		Vector2(-r * 0.55, r * 0.55),
		Vector2(-r * 0.72, -r * 0.15),
		Vector2(-r * 0.42, -r * 0.85),
	])


static func player_visor(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.28, -r * 0.78),
		Vector2(r * 0.28, -r * 0.78),
		Vector2(r * 0.22, -r * 0.55),
		Vector2(-r * 0.22, -r * 0.55),
	])


static func fodder_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.15),
		Vector2(r * 0.55, -r * 0.35),
		Vector2(r * 0.7, r * 0.55),
		Vector2(0.0, r * 0.95),
		Vector2(-r * 0.7, r * 0.55),
		Vector2(-r * 0.55, -r * 0.35),
	])


static func elite_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.45),
		Vector2(r * 0.35, -r * 0.95),
		Vector2(r * 0.95, -r * 0.55),
		Vector2(r * 0.7, r * 0.15),
		Vector2(r * 0.55, r * 0.85),
		Vector2(0.0, r * 0.65),
		Vector2(-r * 0.55, r * 0.85),
		Vector2(-r * 0.7, r * 0.15),
		Vector2(-r * 0.95, -r * 0.55),
		Vector2(-r * 0.35, -r * 0.95),
	])


static func boss_silhouette(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(0.0, -r * 1.55),
		Vector2(r * 0.28, -r * 1.15),
		Vector2(r * 0.85, -r * 0.85),
		Vector2(r * 1.15, -r * 0.15),
		Vector2(r * 0.85, r * 0.45),
		Vector2(r * 0.45, r * 1.05),
		Vector2(0.0, r * 0.75),
		Vector2(-r * 0.45, r * 1.05),
		Vector2(-r * 0.85, r * 0.45),
		Vector2(-r * 1.15, -r * 0.15),
		Vector2(-r * 0.85, -r * 0.85),
		Vector2(-r * 0.28, -r * 1.15),
	])


static func boss_cape(radius: float) -> PackedVector2Array:
	var r := radius
	return PackedVector2Array([
		Vector2(-r * 0.55, -r * 0.2),
		Vector2(r * 0.55, -r * 0.2),
		Vector2(r * 1.05, r * 0.95),
		Vector2(0.0, r * 1.35),
		Vector2(-r * 1.05, r * 0.95),
	])


static func silhouette_for_role(role: String, radius: float) -> PackedVector2Array:
	match role:
		"elite":
			return elite_silhouette(radius)
		"boss":
			return boss_silhouette(radius)
		_:
			return fodder_silhouette(radius)
