// Shared pieces of the Sovereign Drift II hull shaders.
// Ship meshes carry: UV.x = material band, UV.y = flex weight, COLOR = (AO, part random, phase).

const int M_HULL = 0;
const int M_TRIM = 1;
const int M_ACCENT = 2;
const int M_GLOW = 3;
const int M_ENGINE = 4;
const int M_GLASS = 5;
const int M_SPECIAL = 6;
const int M_BELL = 7;

// Per-ship values set by ShipModel3D.
instance uniform vec3 team_color : source_color = vec3(0.15, 0.45, 1.0);
instance uniform float thrust = 0.35;
instance uniform float damage = 0.0;
instance uniform float flash = 0.0;
instance uniform float ship_len = 100.0;
// Hyperspace / construction wipe: fragments with dot(pos, xyz) > w are cut. w >= 1e5 disables it.
instance uniform vec4 clip_plane = vec4(0.0, 0.0, -1.0, 1000000.0);
instance uniform vec3 clip_glow : source_color = vec3(0.4, 0.8, 1.0);
instance uniform float seed = 0.0;
// 0 = plain hull, 1 = cloaked: drawn as a stippled ghost with a team-colour rim.
instance uniform float cloak = 0.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying float v_mat;
varying float v_flex;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float hash31(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x),
			mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x),
			mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise3(p);
		p = p * 2.03 + vec3(17.1, 3.7, 9.2);
		a *= 0.5;
	}
	return s;
}

// Pick the projection plane from the model-space normal. Returns 2D coords plus the two
// model-space axes they run along (for bending the normal) and an axis id.
void planar(vec3 p, vec3 n, out vec2 uv, out vec3 ax_u, out vec3 ax_v, out int axis) {
	vec3 a = abs(n);
	if (a.x >= a.y && a.x >= a.z) {
		uv = p.zy; ax_u = vec3(0, 0, 1); ax_v = vec3(0, 1, 0); axis = 0;
	} else if (a.y >= a.z) {
		uv = p.xz; ax_u = vec3(1, 0, 0); ax_v = vec3(0, 0, 1); axis = 1;
	} else {
		uv = p.xy; ax_u = vec3(1, 0, 0); ax_v = vec3(0, 1, 0); axis = 2;
	}
}

// Voronoi: x = distance to nearest cell edge, y = cell hash.
vec2 voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) { md = d; mr = r; mg = g; }
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec2(md, hash21(n + mg));
}

// Scorch and ember cracks for damaged ships.
void apply_damage(vec3 p, inout vec3 albedo, inout vec3 emission, inout float rough) {
	if (damage <= 0.001) {
		return;
	}
	float sc = 9.0 / max(ship_len, 1.0);
	float n = fbm3(p * sc + seed * 7.0);
	// scorch spreads in patches and stops at about half the hull: a ship burnt black all over
	// loses its shape and its team colour
	float at = mix(1.05, 0.7, damage);
	float burn = smoothstep(at, at + 0.12, n + 0.25);
	albedo = mix(albedo, vec3(0.02, 0.016, 0.014), burn * 0.9);
	rough = mix(rough, 0.95, burn);
	float crack = smoothstep(0.014, 0.0, abs(n + 0.25 - at));
	float flick = 0.6 + 0.4 * sin(TIME * 9.0 + n * 40.0);
	emission += vec3(1.9, 0.5, 0.09) * crack * flick * smoothstep(0.1, 0.5, damage);
}

// Returns true when the fragment is cut by the wipe plane; adds a glowing lip at the cut.
bool wipe(vec3 p, inout vec3 emission) {
	if (clip_plane.w > 99999.0) {
		return false;
	}
	float d = dot(p, clip_plane.xyz) - clip_plane.w;
	if (d > 0.0) {
		return true;
	}
	float band = ship_len * 0.02 + 0.2;
	float e = smoothstep(-band, 0.0, d);
	emission += clip_glow * e * e * 8.0;
	return false;
}

// Cloaked ships are a ghost: most fragments are dropped on a screen-space pattern (fc = FRAGCOORD.xy),
// with a band of thicker cover sweeping down the hull.
bool cloak_cut(vec2 fc, vec3 p) {
	if (cloak <= 0.001) {
		return false;
	}
	float d = fract(52.9829189 * fract(dot(floor(fc), vec2(0.06711056, 0.00583715))));
	float sweep = 0.5 + 0.5 * sin(p.z * 34.0 / max(ship_len, 1.0) - TIME * 2.2 + seed);
	float keep = mix(1.0, 0.14 + 0.2 * sweep * sweep, cloak);
	return d > keep;
}

// What is left of a cloaked hull: dark glass, a rim in the team colour and a travelling shimmer line.
void apply_cloak(vec3 p, float ndv, inout vec3 albedo, inout vec3 emission) {
	if (cloak <= 0.001) {
		return;
	}
	float rim = 1.0 - clamp(ndv, 0.0, 1.0);
	rim *= rim;
	float band = smoothstep(0.9, 1.0, sin(p.z * 34.0 / max(ship_len, 1.0) - TIME * 2.2 + seed));
	albedo = mix(albedo, albedo * 0.1, cloak);
	emission = mix(emission, emission * 0.12, cloak) + team_color * cloak * (0.1 + 1.5 * rim + 1.4 * band);
}
