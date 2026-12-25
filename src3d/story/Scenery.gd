## SD2StoryScenery -- the worlds behind a story mission: the winter Earth
## under the last convoy, Mercury and the wounded Sun, the broken moon,
## Aurelia.  Each is drawn at the back of the scene (never in front of a
## ship) and rides with the camera, so it sits at the horizon like a real
## planet however far the fleet travels.
##
## The table below names the bodies of every mission; directions point
## from the fleet toward the body (ships fly -Z, +Y is up).
class_name SD2StoryScenery
extends Node3D

const DIST := 20000.0

## mission id -> list of bodies.  kinds: planet, sun, web, ring.
const SCENES := {
	"m01_slipway": [
		{"name": "sun", "kind": "sun", "dir": Vector3(0.12, 0.2, -1), "size": 2.0, "color": Color(1.0, 0.62, 0.3), "wound": 0.55, "light": true},
		{"name": "ceres", "kind": "planet", "dir": Vector3(-0.22, -0.95, 0.1), "size": 43.0, "style": "rock",
			"low": Color(0.13, 0.12, 0.12), "mid": Color(0.3, 0.28, 0.26), "high": Color(0.52, 0.5, 0.47), "atmo": Color(0, 0, 0), "seed": 3.0},
	],
	"m02_last_convoy": [
		{"name": "sun", "kind": "sun", "dir": Vector3(0.1, 0.22, -1), "size": 2.6, "color": Color(1.0, 0.66, 0.34), "wound": 0.6, "light": true},
		{"name": "earth", "kind": "planet", "dir": Vector3(-0.1, -0.97, 0.16), "size": 47.0, "style": "earth",
			"low": Color(0.02, 0.07, 0.16), "mid": Color(0.2, 0.26, 0.24), "high": Color(0.62, 0.68, 0.74), "atmo": Color(0.35, 0.6, 1.0),
			"cloud": 0.7, "ice": 0.85, "city": 0.5, "seed": 11.0},
		{"name": "luna", "kind": "planet", "dir": Vector3(-0.9, 0.05, -0.3), "size": 2.4, "style": "rock",
			"low": Color(0.2, 0.2, 0.21), "mid": Color(0.42, 0.42, 0.43), "high": Color(0.7, 0.7, 0.7), "atmo": Color(0, 0, 0), "seed": 5.0},
	],
	"m03_hammerfall": [
		{"name": "wound", "kind": "sun", "dir": Vector3(0.0, -0.4, -0.92), "size": 24.0, "hero": true, "color": Color(1.0, 0.56, 0.22), "wound": 1.0, "light": true},
		{"name": "mercury", "kind": "planet", "dir": Vector3(-0.5, -0.76, -0.42), "size": 22.0, "style": "rock", "layer": 2,
			"low": Color(0.09, 0.075, 0.07), "mid": Color(0.22, 0.19, 0.17), "high": Color(0.4, 0.35, 0.31), "atmo": Color(0, 0, 0), "seed": 7.0},
	],
	"m04_dead_reckoning": [
		{"name": "sun", "kind": "sun", "dir": Vector3(0.5, 0.25, 0.83), "size": 0.5, "color": Color(1.0, 0.74, 0.5), "light": true},
		{"name": "giant", "kind": "planet", "dir": Vector3(-0.5, -0.42, -0.76), "size": 13.0, "hero": true, "style": "gas",
			"low": Color(0.08, 0.16, 0.3), "mid": Color(0.2, 0.36, 0.52), "high": Color(0.56, 0.7, 0.8), "atmo": Color(0.3, 0.5, 0.9), "seed": 2.0,
			"ring": Color(0.7, 0.76, 0.86)},
	],
	"m05_tidewrack": [
		{"name": "sun", "kind": "sun", "dir": Vector3(-0.5, 0.3, 0.8), "size": 1.2, "color": Color(0.8, 1.0, 0.86), "light": true},
		{"name": "deep", "kind": "planet", "dir": Vector3(0.12, -0.96, -0.2), "size": 45.0, "style": "ocean",
			"low": Color(0.0, 0.07, 0.1), "mid": Color(0.02, 0.2, 0.22), "high": Color(0.16, 0.4, 0.36), "atmo": Color(0.2, 0.9, 0.75),
			"cloud": 0.55, "seed": 21.0},
	],
	"m06_the_web": [
		{"name": "star", "kind": "sun", "dir": Vector3(-0.1, -0.45, -0.89), "size": 4.5, "hero": true, "color": Color(1.0, 0.3, 0.16), "light": true},
		{"name": "web", "kind": "web", "dir": Vector3(-0.1, -0.45, -0.89), "size": 40.0, "color": Color(0.8, 0.62, 1.0), "strength": 0.8},
	],
	"m07_cutstrand": [
		{"name": "sun", "kind": "sun", "dir": Vector3(-0.6, 0.3, 0.74), "size": 0.9, "color": Color(1.0, 0.9, 0.8), "light": true},
		{"name": "giant", "kind": "planet", "dir": Vector3(-0.8, -0.35, -0.5), "size": 15.0, "style": "gas",
			"low": Color(0.16, 0.1, 0.07), "mid": Color(0.36, 0.25, 0.17), "high": Color(0.62, 0.52, 0.4), "atmo": Color(0.9, 0.6, 0.35), "seed": 9.0},
		{"name": "moon", "kind": "planet", "dir": Vector3(-0.15, -0.5, -0.85), "size": 20.0, "hero": true, "style": "broken", "layer": 2,
			"low": Color(0.1, 0.1, 0.11), "mid": Color(0.24, 0.24, 0.26), "high": Color(0.45, 0.45, 0.48), "atmo": Color(0, 0, 0), "crack": 1.0, "seed": 13.0},
	],
	"m08_deep_water": [
		{"name": "giant", "kind": "planet", "dir": Vector3(0.2, -0.95, -0.24), "size": 52.0, "style": "gas",
			"low": Color(0.01, 0.1, 0.09), "mid": Color(0.05, 0.3, 0.24), "high": Color(0.36, 0.62, 0.48), "atmo": Color(0.3, 1.0, 0.7), "seed": 17.0},
	],
	"m09_lantern_road": [
		{"name": "star", "kind": "sun", "dir": Vector3(0.0, -0.42, -0.9), "size": 9.0, "hero": true, "color": Color(1.0, 0.72, 0.3), "light": true, "power": 1.35, "corona": 0.9},
		{"name": "web", "kind": "web", "dir": Vector3(0.0, -0.42, -0.9), "size": 40.0, "color": Color(0.9, 0.74, 1.0), "strength": 0.5},
	],
	"m10_brood_war": [
		{"name": "sun", "kind": "sun", "dir": Vector3(-0.62, 0.3, 0.72), "size": 1.0, "color": Color(1.0, 0.86, 0.55), "light": true},
		{"name": "giant", "kind": "planet", "dir": Vector3(0.2, -0.5, -0.84), "size": 24.0, "hero": true, "style": "gas",
			"low": Color(0.1, 0.05, 0.16), "mid": Color(0.3, 0.17, 0.4), "high": Color(0.62, 0.48, 0.7), "atmo": Color(0.7, 0.4, 1.0), "seed": 29.0,
			"ring": Color(0.8, 0.7, 0.9)},
	],
	"m11_aurelia": [
		{"name": "sun", "kind": "sun", "dir": Vector3(0.5, 0.45, 0.74), "size": 2.6, "color": Color(1.0, 0.84, 0.5), "light": true},
		{"name": "loom", "kind": "web", "dir": Vector3(0.5, 0.45, 0.74), "size": 14.0, "color": Color(0.9, 0.7, 1.0), "strength": 0.6},
		{"name": "aurelia", "kind": "planet", "dir": Vector3(0.26, -0.84, -0.48), "size": 46.0, "hero": true, "style": "earth",
			"low": Color(0.0, 0.16, 0.2), "mid": Color(0.1, 0.36, 0.2), "high": Color(0.74, 0.66, 0.36), "atmo": Color(0.4, 0.9, 0.9),
			"cloud": 0.5, "ice": 0.25, "seed": 41.0},
	],
	"m12_cut_the_thread": [
		{"name": "sun", "kind": "sun", "dir": Vector3(0.0, -0.36, -0.93), "size": 15.0, "hero": true, "color": Color(1.0, 0.74, 0.32), "light": true, "power": 1.3, "corona": 0.9},
		{"name": "loom", "kind": "web", "dir": Vector3(0.0, -0.36, -0.93), "size": 62.0, "color": Color(0.92, 0.72, 1.0), "strength": 1.0},
		{"name": "aurelia", "kind": "planet", "dir": Vector3(0.5, 0.1, 0.86), "size": 3.2, "style": "earth",
			"low": Color(0.0, 0.16, 0.2), "mid": Color(0.1, 0.36, 0.2), "high": Color(0.74, 0.66, 0.36), "atmo": Color(0.4, 0.9, 0.9),
			"cloud": 0.5, "ice": 0.25, "seed": 41.0},
	],
}

const NOISE := """
float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 6; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}
"""

## Every body is pushed to the very back of the depth range, so nothing in
## the battle can ever be hidden behind it; `layer` orders the bodies.
const BACK := """
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * (0.000002 * (1.0 + layer));
"""

const PLANET := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform vec3 low : source_color = vec3(0.02, 0.07, 0.16);
uniform vec3 mid : source_color = vec3(0.2, 0.3, 0.2);
uniform vec3 high : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 atmo : source_color = vec3(0.3, 0.6, 1.0);
uniform float cloud = 0.0;
uniform float ice = 0.0;
uniform float city = 0.0;
uniform float crack = 0.0;
uniform float bands = 0.0;
uniform float ocean = 0.0;
uniform float rough = 0.0;
uniform float seed = 0.0;
uniform float layer = 0.0;
varying vec3 obj;
varying vec3 wn;
%s
void vertex() {
	obj = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
%s
}
void fragment() {
	vec3 p = normalize(obj);
	vec3 q = p + vec3(seed);
	float h = fbm(q * 2.2);
	float detail = fbm(q * 9.0);
	h = mix(h, h * 0.75 + detail * 0.25, 0.8);
	vec3 base = mix(low, mid, smoothstep(0.44 + ocean * 0.06, 0.5 + ocean * 0.06, h));
	base = mix(base, high, smoothstep(0.56, 0.74, h));
	float land = smoothstep(0.44 + ocean * 0.06, 0.5 + ocean * 0.06, h);
	if (bands > 0.0) {
		float warp = fbm(q * vec3(1.5, 5.0, 1.5)) - 0.5;
		float b = fbm(vec3(p.y * 5.0 + warp * 0.55, seed, warp * 0.3));
		float b2 = 0.5 + 0.5 * sin(p.y * 26.0 + warp * 5.0 + seed);
		vec3 g = mix(low, mid, smoothstep(0.3, 0.55, b));
		g = mix(g, high, smoothstep(0.5, 0.78, b) * (0.55 + 0.45 * b2));
		float storm = smoothstep(0.7, 0.78, fbm(q * vec3(3.0, 7.0, 3.0) + vec3(4.0)));
		g = mix(g, high * 1.15, storm * 0.5);
		base = mix(base, g, bands);
		land = 1.0;
	}
	if (rough > 0.0) {
		// craters: dark floors and bright rims from a cell pattern
		float c = vnoise(q * 14.0);
		float rim = smoothstep(0.62, 0.7, c) - smoothstep(0.7, 0.8, c);
		base *= 1.0 - rough * 0.35 * smoothstep(0.7, 0.86, c);
		base += high * rim * 0.25 * rough;
	}
	float lat = abs(p.y) + (h - 0.5) * 0.3;
	base = mix(base, vec3(0.86, 0.92, 0.98), smoothstep(1.0 - ice * 0.62, 1.04 - ice * 0.56, lat + ice * 0.1) * step(0.01, ice));
	float cl = fbm(q * 3.6 + vec3(TIME * 0.0025, 0.0, TIME * 0.0015));
	float cl2 = fbm(q * 8.0 - vec3(TIME * 0.002));
	float cover = smoothstep(0.5, 0.72, cl * 0.72 + cl2 * 0.28 + cloud * 0.12) * cloud;
	base = mix(base, vec3(0.92, 0.95, 1.0), cover);
	vec3 n = normalize(wn);
	float d = dot(n, normalize(sun_dir));
	float light = smoothstep(-0.14, 0.42, d);
	vec3 col = base * (0.05 + light * 0.78);
	// the sea catches the sun
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float spec = pow(max(dot(reflect(-normalize(sun_dir), n), view_w), 0.0), 40.0);
	col += vec3(1.0, 0.9, 0.75) * spec * (1.0 - land) * (1.0 - cover) * 0.7 * step(0.5, ocean + step(0.01, cloud));
	// cities on the night side
	float lights = smoothstep(0.74, 0.8, vnoise(q * 46.0)) * smoothstep(0.5, 0.62, vnoise(q * 7.0 + vec3(3.0)));
	col += vec3(1.0, 0.72, 0.35) * lights * land * (1.0 - light) * (1.0 - cover) * city * 1.6;
	// a world split open
	if (crack > 0.0) {
		float f1 = abs(fbm(q * 2.6 + vec3(8.0)) - 0.5);
		float line = 1.0 - smoothstep(0.0, 0.035, f1);
		float glow = 1.0 - smoothstep(0.0, 0.14, f1);
		float gap = smoothstep(0.0, 0.7, p.x * 0.8 + p.y * 0.4 + 0.35);
		col = mix(col, vec3(0.0), line * gap);
		col += vec3(1.0, 0.36, 0.1) * (glow * 0.7 + line * 2.6) * gap * crack;
	}
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rimf = pow(1.0 - ndv, 3.0);
	col += atmo * rimf * (0.05 + light * 0.6);
	// starlight on the limb, so a night side still reads as a world
	col += (base * 0.5 + vec3(0.035, 0.04, 0.05)) * pow(1.0 - ndv, 2.5) * 0.5;
	col = mix(col, col + atmo * 0.1 * light, 1.0 - ndv);
	ALBEDO = col;
}
"""

const HALO := """
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, cull_back, depth_draw_never;
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform vec3 atmo : source_color = vec3(0.3, 0.6, 1.0);
uniform float limb = 0.36;
uniform float layer = 0.0;
varying vec3 wn;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
%s
}
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float outside = pow(clamp(ndv / limb, 0.0, 1.0), 2.4);
	float inside = exp(-(ndv - limb) * 7.0);
	float a = ndv < limb ? outside : inside;
	float light = smoothstep(-0.35, 0.3, dot(normalize(wn), normalize(sun_dir)));
	ALBEDO = atmo * a * (0.04 + light) * 0.55;
}
"""

const SUN := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.35);
uniform float wound = 0.0;
uniform float power = 3.4;
uniform vec3 wound_at = vec3(0.3, 0.2, 0.93);
uniform float layer = 0.0;
varying vec3 obj;
%s
void vertex() {
	obj = VERTEX;
%s
}
void fragment() {
	vec3 p = normalize(obj);
	float t = TIME * 0.02;
	float g = fbm(p * 14.0 + vec3(t, -t, t * 0.5));
	float big = fbm(p * 3.0 - vec3(t * 0.3));
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float limb = 0.45 + 0.55 * pow(ndv, 0.5);
	vec3 hot = mix(tint, vec3(1.0, 0.95, 0.85), 0.4);
	vec3 col = mix(tint * 0.75, hot, smoothstep(0.3, 0.7, g * 0.6 + big * 0.4)) * limb * power;
	if (wound > 0.0) {
		// the cold spot: a dark, ragged sore with a dull red edge
		float d = distance(p, normalize(wound_at));
		float edge = d + (fbm(p * 7.0 + vec3(t * 2.0)) - 0.5) * 0.3;
		float r = 0.16 + 0.34 * wound;
		float core = 1.0 - smoothstep(r * 0.5, r, edge);
		float ring = (1.0 - smoothstep(r, r * 1.5, edge)) * (1.0 - core);
		col = mix(col, vec3(0.5, 0.07, 0.02), ring * 0.8);
		col = mix(col, vec3(0.035, 0.012, 0.02), core);
		float vein = 1.0 - smoothstep(0.0, 0.03, abs(fbm(p * 5.0 + vec3(2.0)) - 0.5));
		col = mix(col, vec3(0.2, 0.03, 0.01), vein * (1.0 - smoothstep(r, r * 2.6, d)) * 0.8);
	}
	ALBEDO = col;
}
"""

const CORONA := """
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.35);
uniform float disc = 0.2;       // the star's radius as a share of the card
uniform float power = 1.0;
uniform float layer = 0.0;
%s
void vertex() {
%s
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float x = max(r - disc * 0.96, 0.0) / (1.0 - disc);
	float rays = fbm(vec3(cos(a) * 3.0, sin(a) * 3.0, TIME * 0.03 + r * 1.5));
	float streak = fbm(vec3(cos(a) * 11.0, sin(a) * 11.0, 4.0));
	float glow = exp(-x * 7.0) * 1.1 + exp(-x * 2.4) * 0.3 * (0.4 + rays * 1.2) + exp(-x * 4.0) * 0.35 * smoothstep(0.45, 0.8, streak);
	glow *= 1.0 - smoothstep(0.75, 1.0, r);
	glow *= step(disc * 0.9, r) + (1.0 - step(disc * 0.9, r)) * 0.0;
	ALBEDO = tint * glow * power;
}
"""

const WEB := """
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.85, 0.65, 1.0);
uniform float strength = 1.0;
uniform float hole = 0.08;      // the star sits in the middle
uniform float layer = 0.0;
%s
void vertex() {
%s
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	// uneven spokes, hand-spun
	float n = 26.0;
	float ai = a / 6.2831853 * n;
	float cell = floor(ai);
	float jitter = (hash(vec3(cell, 3.0, 1.0)) - 0.5) * 0.5;
	float fa = abs(fract(ai) - 0.5 - jitter * 0.0);
	float w = 0.012 / max(r, 0.05);
	float spoke = 1.0 - smoothstep(0.0, w * n * 0.16, abs(fract(ai + jitter) - 0.5));
	// rings sag between the spokes
	float sag = 0.022 * (1.0 - pow(abs(fract(ai + jitter) - 0.5) * 2.0, 2.0)) * (0.5 + r);
	float k = 15.0;
	float rr = (r + sag) * k + a / 6.2831853;
	float ring = 1.0 - smoothstep(0.0, 0.11, abs(fract(rr) - 0.5));
	ring *= 0.6 + 0.4 * hash(vec3(floor(rr), cell, 7.0));
	// light being drawn down the spokes into the dark
	float pulse = 0.5 + 0.5 * sin(r * 34.0 + TIME * 1.3 + cell * 2.4);
	float lines = spoke * (0.3 + 0.6 * pow(pulse, 6.0)) + ring * 0.75;
	float fade = smoothstep(hole, hole * 1.8, r) * (1.0 - smoothstep(0.5, 1.0, r));
	float haze = exp(-r * 4.0) * 0.12;
	ALBEDO = tint * (lines * fade * 0.55 + haze * fade) * strength + vec3(fa * 0.0);
}
"""

const RING := """
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.8, 0.8, 0.9);
uniform vec3 sun_dir = vec3(0.0, 0.3, -1.0);
uniform float inner = 0.56;
uniform float planet = 1.0;     // the planet's radius, in world units
uniform float layer = 0.0;
varying vec3 wp;
varying vec3 centre;
%s
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
%s
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float band = fbm(vec3(r * 34.0, 1.0, 2.0)) * 0.7 + 0.3 * fbm(vec3(r * 120.0, 5.0, 2.0));
	float gap = smoothstep(0.02, 0.0, abs(r - 0.78)) * 0.8;
	float a = smoothstep(inner, inner + 0.03, r) * (1.0 - smoothstep(0.96, 1.0, r)) * (0.25 + band * 0.75) * (1.0 - gap);
	// the far half of the ring passes behind the planet
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 ray = wp - cam;
	float reach = length(ray);
	ray /= reach;
	vec3 oc = cam - centre;
	float bq = dot(oc, ray);
	float disc = bq * bq - (dot(oc, oc) - planet * planet);
	if (disc > 0.0 && (-bq - sqrt(disc)) > 0.0 && (-bq - sqrt(disc)) < reach) {
		discard;
	}
	// and the planet's shadow falls across it
	vec3 s = normalize(sun_dir);
	vec3 rel = wp - centre;
	float bs = dot(rel, s);
	float ds = bs * bs - (dot(rel, rel) - planet * planet);
	float shade = (ds > 0.0 && (-bs - sqrt(ds)) > 0.0) ? 0.12 : 1.0;
	float lit = 0.35 + 0.65 * abs(dot(normalize(rel), s));
	ALBEDO = tint * (0.3 + 0.7 * band) * shade * lit;
	ALPHA = a * 0.85;
}
"""

var bodies := {}                 # name -> {"dir": Vector3, "size": degrees, "node": Node3D}
var sun_dir := Vector3(0, 0.3, -1).normalized()   # toward the light


## The bodies of a mission (empty when it has none).
static func bodies_for(mission_id: String) -> Array:
	return SCENES.get(mission_id, [])


## Direction from the fleet to a named body, or ZERO.
func direction(body: String) -> Vector3:
	if bodies.has(body):
		return bodies[body].dir
	return Vector3.ZERO


func has_body(body: String) -> bool:
	return bodies.has(body)


## The body the mission is about (the camera opens facing it), or "".
func hero() -> String:
	for b in bodies_for(_mission):
		if bool(b.get("hero", false)):
			return str(b.name)
	return ""


## The camera yaw that looks toward a body, set a little to one side.
func yaw_to(body: String, aside := 0.22) -> float:
	var d := direction(body)
	if d == Vector3.ZERO:
		return NAN
	return atan2(-d.x, -d.z) + aside


## Build the scene of a mission.  Returns self, already holding its bodies.
func build(mission_id: String) -> SD2StoryScenery:
	name = "StoryScenery"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var list: Array = bodies_for(mission_id)
	for b in list:
		if bool(b.get("light", false)):
			sun_dir = (b.dir as Vector3).normalized()
	var order := 0.0
	for b in list:
		var dir: Vector3 = (b.dir as Vector3).normalized()
		var size := float(b.size)
		var layer := float(b.get("layer", 1 if b.kind == "planet" else 0)) * 8.0 + order
		order += 1.0
		var node: Node3D = null
		match str(b.kind):
			"planet":
				node = _planet(b, dir, size, layer)
			"sun":
				node = _sun(b, dir, size, layer)
			"web":
				node = _card(WEB % [NOISE, BACK], dir, size, layer + 40.0, {"tint": b.get("color", Color(0.85, 0.65, 1.0)),
					"strength": float(b.get("strength", 1.0)), "hole": 0.06})
		if node != null:
			node.name = str(b.name).capitalize()
			add_child(node)
		bodies[str(b.name)] = {"dir": dir, "size": size, "node": node, "kind": str(b.kind)}
	return self


## Turn the scene's sunlight to come from the scene's sun (a little from
## above as well, so hulls keep their shape) and take a little of its colour.
func light(sun: DirectionalLight3D) -> void:
	if sun == null or not is_instance_valid(sun):
		return
	var has_light := false
	var tint := Color(1, 1, 1)
	for b in bodies_for(_mission):
		if bool(b.get("light", false)):
			has_light = true
			tint = b.get("color", tint)
	if not has_light:
		return
	var travel := (-sun_dir + Vector3(0, -0.45, 0)).normalized()
	sun.look_at_from_position(Vector3.ZERO, travel, Vector3.UP if absf(travel.y) < 0.95 else Vector3.RIGHT)
	sun.light_color = Color(1, 1, 1).lerp(tint, 0.3)


var _mission := ""


static func make(mission_id: String) -> SD2StoryScenery:
	var s := SD2StoryScenery.new()
	s._mission = mission_id
	return s.build(mission_id)


func _radius(size_deg: float) -> float:
	return DIST * sin(deg_to_rad(clampf(size_deg, 0.1, 80.0)))


func _material(code: String, params: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _ball(mat: Material, radius: float, segments := 96) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * radius
	mi.extra_cull_margin = 16000.0
	return mi


func _planet(b: Dictionary, dir: Vector3, size: float, layer: float) -> Node3D:
	var root := Node3D.new()
	root.position = dir * DIST
	var r := _radius(size)
	var style := str(b.get("style", "rock"))
	var params := {
		"sun_dir": sun_dir, "low": b.get("low", Color(0.1, 0.1, 0.1)), "mid": b.get("mid", Color(0.3, 0.3, 0.3)),
		"high": b.get("high", Color(0.6, 0.6, 0.6)), "atmo": b.get("atmo", Color(0, 0, 0)),
		"cloud": float(b.get("cloud", 0.0)), "ice": float(b.get("ice", 0.0)), "city": float(b.get("city", 0.0)),
		"crack": float(b.get("crack", 0.0)), "seed": float(b.get("seed", 0.0)), "layer": layer,
		"bands": 1.0 if style == "gas" else 0.0, "ocean": 1.0 if style == "ocean" else 0.0,
		"rough": 1.0 if style in ["rock", "broken"] else 0.0,
	}
	var ball := _ball(_material(PLANET % [NOISE, BACK], params), r)
	# a lazy spin and a tilt, so no two worlds sit the same way up
	root.add_child(ball)
	# its equator faces the fleet (never a blank polar cap), with a tilt and
	# a turn of its own so no two worlds sit the same way up
	ball.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	ball.rotate_object_local(Vector3(0, 0, 1), fmod(float(b.get("seed", 0.0)) * 0.37, 0.9) - 0.45)
	ball.rotate_object_local(Vector3(0, 1, 0), float(b.get("seed", 0.0)))
	var atmo: Color = b.get("atmo", Color(0, 0, 0))
	if atmo.r + atmo.g + atmo.b > 0.01:
		var k := 1.07
		var halo := _ball(_material(HALO % [BACK], {"sun_dir": sun_dir, "atmo": atmo, "limb": sqrt(1.0 - 1.0 / (k * k)), "layer": layer + 0.5}), r * k, 64)
		root.add_child(halo)
	if b.has("ring"):
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		var ring := MeshInstance3D.new()
		ring.mesh = quad
		ring.material_override = _material(RING % [NOISE, BACK], {"tint": b.ring, "sun_dir": sun_dir, "layer": layer + 0.7, "planet": r})
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale = Vector3.ONE * r * 2.3
		# lay the ring nearly edge-on to the fleet
		ring.rotation = Vector3(deg_to_rad(78.0), 0.4, deg_to_rad(12.0))
		ring.extra_cull_margin = 16000.0
		root.add_child(ring)
	if style == "broken":
		# the pieces that came away
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		for i in 14:
			var cp := params.duplicate()
			cp["crack"] = 0.0
			cp["seed"] = 50.0 + i
			cp["layer"] = layer + 1.0 + i * 0.05
			var cr := r * rng.randf_range(0.03, 0.16)
			var chunk := _ball(_material(PLANET % [NOISE, BACK], cp), cr, 24)
			var out := rng.randf_range(1.05, 1.9)
			var ang := rng.randf_range(-0.9, 0.5)
			chunk.position = (side * cos(ang) + up * sin(ang)) * r * out + dir * rng.randf_range(-0.2, 0.2) * r
			chunk.scale = Vector3(cr * rng.randf_range(0.7, 1.3), cr * rng.randf_range(0.6, 1.1), cr)
			chunk.rotation = Vector3(rng.randf() * 6.0, rng.randf() * 6.0, rng.randf() * 6.0)
			root.add_child(chunk)
	return root


func _sun(b: Dictionary, dir: Vector3, size: float, layer: float) -> Node3D:
	var root := Node3D.new()
	root.position = dir * DIST
	var r := _radius(size)
	var tint: Color = b.get("color", Color(1.0, 0.7, 0.35))
	# the wound faces the fleet, a little off-centre
	var ball := _ball(_material(SUN % [NOISE, BACK], {"tint": tint, "wound": float(b.get("wound", 0.0)), "layer": layer, "power": float(b.get("power", 1.9 if size < 8.0 else 1.35)),
		"wound_at": Vector3(0.28, 0.18, 0.94)}), r, 64)
	root.add_child(ball)
	# face the sore toward the camera: the ball's +Z looks back along dir
	ball.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	var reach := clampf(9.0 / maxf(size, 0.3), 2.6, 26.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var card := MeshInstance3D.new()
	card.mesh = quad
	card.material_override = _material(CORONA % [NOISE, BACK], {"tint": tint, "disc": 1.0 / reach, "layer": layer - 0.5,
		"power": clampf(0.75 - size * 0.012, 0.4, 0.75) * float(b.get("corona", 1.0))})
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.scale = Vector3.ONE * r * reach
	card.extra_cull_margin = 16000.0
	root.add_child(card)
	card.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	return root


func _card(code: String, dir: Vector3, size: float, layer: float, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = dir * DIST
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var card := MeshInstance3D.new()
	card.mesh = quad
	params["layer"] = layer
	card.material_override = _material(code, params)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.scale = Vector3.ONE * DIST * tan(deg_to_rad(clampf(size, 1.0, 75.0)))
	card.extra_cull_margin = 16000.0
	root.add_child(card)
	card.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	return root


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		global_position = cam.global_position
