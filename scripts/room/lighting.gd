extends RefCounted
## Time-of-day lighting presets (docs/ART_DIRECTION.md 4.3). One table drives the desk's 3D lights,
## the colour of shadows, the wall and the sky in the window, so the room tells the time.

const PRESETS := {
	"morning": {"key": Color("ffe7c7"), "key_energy": 0.80, "key_pitch": -24.0, "shadow": Color("8c9bb5"), "shadow_energy": 0.55,
		"wall": Color("ede4d6"), "sky_top": Color("cfe3f0"), "sky_bottom": Color("f7e7d2"), "monitor": 0.15, "outline": 1.0, "night": 0.0},
	"day": {"key": Color("fff6e8"), "key_energy": 0.85, "key_pitch": -52.0, "shadow": Color("97a3b8"), "shadow_energy": 0.60,
		"wall": Color("f2ece2"), "sky_top": Color("b9d6ee"), "sky_bottom": Color("e4eef5"), "monitor": 0.10, "outline": 1.0, "night": 0.0},
	"dusk": {"key": Color("ffb27a"), "key_energy": 0.85, "key_pitch": -13.0, "shadow": Color("7d6b93"), "shadow_energy": 0.55,
		"wall": Color("e7c9b0"), "sky_top": Color("6c5b8c"), "sky_bottom": Color("f2a981"), "monitor": 0.40, "outline": 0.9, "night": 0.35},
	"night": {"key": Color("8a9ad0"), "key_energy": 0.22, "key_pitch": -40.0, "shadow": Color("2e3552"), "shadow_energy": 0.85,
		"wall": Color("3a3f55"), "sky_top": Color("1c2440"), "sky_bottom": Color("2e3552"), "monitor": 1.0, "outline": 0.75, "night": 1.0},
}
## [hour, preset]; the clock blends between neighbours.
const TIMELINE := [[0.0, "night"], [6.0, "night"], [7.5, "morning"], [10.5, "morning"], [11.5, "day"],
	[16.0, "day"], [17.5, "dusk"], [18.8, "dusk"], [19.8, "night"], [24.0, "night"]]


## The blended preset for a clock time in minutes.
static func at(minutes: float) -> Dictionary:
	var h := fposmod(minutes / 60.0, 24.0)
	for i in TIMELINE.size() - 1:
		var a: Array = TIMELINE[i]
		var b: Array = TIMELINE[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var span := float(b[0]) - float(a[0])
			var t := 0.0 if span <= 0.0 else (h - float(a[0])) / span
			return blend(PRESETS[a[1]], PRESETS[b[1]], smoothstep(0.0, 1.0, t))
	return PRESETS["night"].duplicate()


static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = (a[key] as Color).lerp(b[key], t) if a[key] is Color else lerpf(float(a[key]), float(b[key]), t)
	return out
