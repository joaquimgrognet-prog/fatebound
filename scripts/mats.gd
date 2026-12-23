class_name Mats
## Matières PBR partagées et shaders du décor.

const DIR := "res://assets/textures/"

static var _cache := {}


static func tex(id: String) -> Texture2D:
	return load(DIR + id + ".png")


## Matière PBR ; `scale` = répétitions par mètre (projection monde si triplanar).
static func pbr(id: String, scale := 0.5, tint := Color.WHITE, triplanar := true, local := false) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [id, scale, tint, triplanar, local]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex(id + "_a")
	m.roughness_texture = tex(id + "_a")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	m.normal_enabled = true
	m.normal_texture = tex(id + "_n")
	m.uv1_scale = Vector3.ONE * scale
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar and not local
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func metal(color: Color, rough := 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 1.0
	m.roughness = rough
	return m


static func shader(code: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _cache.has(code):
		var s := Shader.new()
		s.code = code
		_cache[code] = s
	m.shader = _cache[code]
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


static func terrain() -> ShaderMaterial:
	return shader(TERRAIN, {
		"ground_a": tex("ground_a"), "ground_n": tex("ground_n"),
		"rock_a": tex("rock_a"), "rock_n": tex("rock_n"),
		"sand_a": tex("sand_a"), "sand_n": tex("sand_n"),
	})


static func foliage(id: String, tint: Color, sway := 1.0) -> ShaderMaterial:
	return shader(FOLIAGE, {"leaf": tex(id), "tint": tint, "sway": sway})


static func cloth(color: Color, sway := 0.0) -> ShaderMaterial:
	return shader(CLOTH, {"weave_a": tex("cloth_a"), "weave_n": tex("cloth_n"), "tint": color, "sway": sway})


const TERRAIN := "shader_type spatial;
uniform sampler2D ground_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 bump(vec3 t, float k) { t = t * 2.0 - 1.0; t.xy *= k; return t; }
void fragment() {
	vec3 n = normalize(wn);
	vec3 b = pow(abs(n), vec3(5.0));
	b /= b.x + b.y + b.z;
	float macro = texture(ground_a, wp.xz * 0.021).g * 2.2 + texture(sand_a, wp.zx * 0.013).a * 0.35;
	// Deux échelles pour casser la répétition.
	vec4 g = mix(texture(ground_a, wp.xz * 0.42), texture(ground_a, wp.zx * 0.113 + 0.37), 0.4);
	g.rgb *= 1.05 + macro * 0.75;
	vec4 s = texture(sand_a, wp.xz * 0.27);
	vec4 r = texture(rock_a, wp.zy * 0.2) * b.x + texture(rock_a, wp.xz * 0.2) * b.y + texture(rock_a, wp.xy * 0.2) * b.z;
	vec4 r2 = texture(rock_a, wp.xz * 0.06 + wp.y * 0.05);
	r.rgb *= 0.55 + r2.rgb * 1.3;
	float edge = g.g * 0.9 + r2.g * 0.35 - 0.2;
	float k_rock = smoothstep(0.86, 0.72, n.y + edge * 0.18);
	float k_sand = smoothstep(1.35, 0.75, wp.y + edge * 0.9) ;
	float k_snow = smoothstep(8.0, 9.0, wp.y + edge * 2.0) * smoothstep(0.55, 0.8, n.y);
	vec4 c = mix(g, s, k_sand);
	c = mix(c, r, k_rock);
	c = mix(c, vec4(0.83, 0.87, 0.94, 0.55), k_snow);
	float wet = smoothstep(0.75, 0.25, wp.y);
	ALBEDO = c.rgb * mix(1.0, 0.5, wet);
	ROUGHNESS = mix(c.a, 0.25, wet);
	SPECULAR = 0.35;
	vec3 tg = bump(texture(ground_n, wp.xz * 0.42).xyz, 0.8);
	vec3 ts = bump(texture(sand_n, wp.xz * 0.27).xyz, 0.8);
	vec3 ty = mix(mix(tg, ts, k_sand), bump(texture(rock_n, wp.xz * 0.2).xyz, 1.1), k_rock) * (1.0 - k_snow * 0.8);
	vec3 tx = bump(texture(rock_n, wp.zy * 0.2).xyz, 1.1);
	vec3 tz = bump(texture(rock_n, wp.xy * 0.2).xyz, 1.1);
	vec3 d = vec3(0.0, tx.y, tx.x) * b.x + vec3(ty.x, 0.0, -ty.y) * b.y + vec3(tz.x, tz.y, 0.0) * b.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + d), 0.0)).xyz);
}"

const FOLIAGE := "shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 1.0;
varying float shade;
varying vec3 crown;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 0.8 + o.x * 0.15 + o.z * 0.1) * 0.5 + 0.5;
	float flex = COLOR.r * sway;
	VERTEX.x += (sin(TIME * 1.3 + o.x) * 0.05 + sin(TIME * 3.1 + w.x * 2.0 + w.y) * 0.025 * gust) * flex;
	VERTEX.y += sin(TIME * 2.7 + w.z * 2.0 + w.x) * 0.03 * gust * flex;
	VERTEX.z += cos(TIME * 1.1 + o.z) * 0.045 * flex;
	shade = COLOR.g * (0.82 + 0.36 * fract(o.x * 3.7 + o.z * 5.3));
	crown = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec4 t = texture(leaf, UV);
	ALPHA = smoothstep(0.25, 0.6, t.a);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = t.rgb * tint.rgb * shade;
	NORMAL = normalize(crown);
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
	AO = clamp(shade, 0.0, 1.0);
	BACKLIGHT = ALBEDO * vec3(1.1, 1.2, 0.5);
}"

const GRASS := "shader_type spatial;
render_mode cull_disabled;
uniform vec3 hero = vec3(0.0, -99.0, 0.0);
varying vec3 tone;
varying float tip;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	tip = UV.y;
	float wave = sin(TIME * 1.6 + w.x * 0.35 + w.z * 0.22) * 0.5 + 0.5;
	float flutter = sin(TIME * 4.3 + w.x * 3.0 + w.z * 2.0) * 0.12;
	vec3 lean = vec3(0.22 * wave + flutter * 0.4, 0.0, 0.1 * wave + flutter * 0.3) * tip * tip;
	// L'herbe s'écarte sous les pas du mage.
	vec3 away = o - hero;
	float press = smoothstep(1.1, 0.2, length(away)) * tip;
	lean += vec3(away.x, 0.0, away.z) / max(length(away.xz), 0.1) * press * 0.35;
	lean.y -= press * 0.18;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * lean);
	float dry = fract(sin(dot(floor(o.xz * 0.35), vec2(12.98, 78.2))) * 43758.5);
	float one = fract(o.x * 13.1 + o.z * 7.7);
	vec3 low = vec3(0.022, 0.042, 0.01);
	vec3 high = mix(vec3(0.15, 0.24, 0.045), vec3(0.3, 0.29, 0.09), dry * 0.35 + one * 0.35);
	tone = mix(low, high, tip) * (0.8 + one * 0.4);
	tone = mix(tone, COLOR.rgb, COLOR.a);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}
void fragment() {
	ALBEDO = tone;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3 * tip;
	AO = mix(0.35, 1.0, tip);
	BACKLIGHT = tone * 1.3 * tip;
}"

const CLOTH := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.0;
uniform float frost = 0.0;
uniform vec4 rim : source_color = vec4(0.0);
void vertex() {
	float k = COLOR.r * sway;
	VERTEX.x += sin(TIME * 3.0 + VERTEX.y * 4.0 + VERTEX.z * 3.0) * 0.06 * k;
	VERTEX.z += cos(TIME * 2.4 + VERTEX.y * 3.0 + VERTEX.x * 4.0) * 0.07 * k;
}
void fragment() {
	vec4 t = texture(weave_a, UV * 2.0);
	vec3 c = t.rgb * tint.rgb * mix(0.6, 1.0, COLOR.g);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c, vec3(0.6, 0.85, 1.0), frost * 0.7);
	NORMAL_MAP = texture(weave_n, UV * 2.0).xyz;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = mix(t.a, 0.2, frost);
	SPECULAR = 0.3;
	EMISSION = rim.rgb * fres * rim.a * 3.0 + vec3(0.1, 0.35, 0.6) * frost * (fres + 0.15);
}"

const WATER := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 deep : source_color = vec4(0.012, 0.075, 0.105, 1.0);
uniform vec4 shallow : source_color = vec4(0.09, 0.36, 0.36, 1.0);
varying vec3 w;
varying float crest;
vec3 swell(vec2 p, vec2 d, float len, float amp, float speed) {
	float k = 6.2832 / len;
	float f = k * dot(normalize(d), p) - TIME * speed;
	return vec3(normalize(d).x * cos(f) * amp, sin(f) * amp, normalize(d).y * cos(f) * amp);
}
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = swell(w.xz, vec2(1.0, 0.4), 9.0, 0.09, 1.1) + swell(w.xz, vec2(-0.3, 1.0), 5.5, 0.05, 1.6)
		+ swell(w.xz, vec2(0.8, -0.7), 14.0, 0.1, 0.8);
	VERTEX += o;
	crest = o.y;
}
float eye_z(vec2 uv, float d, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}
void fragment() {
	vec3 a = texture(ripple, w.xz * 0.11 + vec2(TIME * 0.018, TIME * 0.011)).xyz * 2.0 - 1.0;
	vec3 b = texture(ripple, w.zx * 0.27 - vec2(TIME * 0.026, -TIME * 0.02)).xyz * 2.0 - 1.0;
	vec3 c = texture(ripple, w.xz * 0.023 + vec2(-TIME * 0.006, TIME * 0.004)).xyz * 2.0 - 1.0;
	float far = clamp(length(VERTEX) / 140.0, 0.0, 1.0);
	vec2 d = (a.xy + b.xy * 0.7 + c.xy * 0.8) * mix(0.17, 0.05, far);
	vec3 n = normalize(vec3(d.x, 1.0, -d.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float raw = textureLod(depth, SCREEN_UV, 0.0).r;
	float thick = eye_z(SCREEN_UV, raw, INV_PROJECTION_MATRIX) + VERTEX.z;
	vec2 uv = SCREEN_UV + d * 0.12 * clamp(thick, 0.0, 1.0);
	float raw2 = textureLod(depth, uv, 0.0).r;
	float thick2 = eye_z(uv, raw2, INV_PROJECTION_MATRIX) + VERTEX.z;
	if (thick2 < 0.0) { uv = SCREEN_UV; thick2 = thick; }
	vec3 under = textureLod(screen, uv, 0.0).rgb;
	float absorb = 1.0 - exp(-thick2 * 0.42);
	vec3 body = mix(shallow.rgb, deep.rgb, 1.0 - exp(-thick2 * 0.16));
	float lace = texture(ripple, w.xz * 0.35 + TIME * 0.03).x + texture(ripple, w.zx * 0.5 - TIME * 0.025).y;
	float shore = smoothstep(1.3, 0.0, thick + sin(TIME * 0.9 + w.x * 0.4 + w.z * 0.3) * 0.25);
	float foam = smoothstep(0.92, 1.25, lace * 0.62 + shore * 0.8) * step(0.01, shore);
	foam = max(foam, smoothstep(0.17, 0.24, crest) * smoothstep(1.0, 1.25, lace) * 0.5);
	ALBEDO = mix(body * absorb, vec3(0.85, 0.9, 0.92), foam);
	EMISSION = under * (1.0 - absorb) * (1.0 - foam);
	ROUGHNESS = mix(0.06, 0.7, foam) + far * 0.1;
	SPECULAR = 0.55;
}"

const SKY := "shader_type sky;
uniform vec3 zenith : source_color = vec3(0.1, 0.24, 0.5);
uniform vec3 horizon : source_color = vec3(0.86, 0.68, 0.5);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.86, 0.7);
uniform vec3 cloud_dark : source_color = vec3(0.36, 0.38, 0.5);
uniform float night = 0.0;
uniform float cover = 0.44;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 6; i++) { s += vnoise(p) * a; p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p; a *= 0.5; }
	return s;
}
void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 sun = LIGHT0_DIRECTION;
	float s = max(dot(EYEDIR, sun), 0.0);
	vec3 c = mix(horizon, zenith, pow(up, 0.42));
	c += LIGHT0_COLOR * (pow(s, 6.0) * 0.05 + pow(s, 60.0) * 0.16) * (1.0 - night * 0.7);
	if (night > 0.01) {
		vec2 g = EYEDIR.xz / (abs(EYEDIR.y) + 0.35) * 90.0;
		float star = hash(floor(g));
		c += vec3(0.8, 0.9, 1.0) * smoothstep(0.985, 1.0, star) * smoothstep(0.45, 0.1, length(fract(g) - 0.5)) * up * night * 2.0;
	}
	c += LIGHT0_COLOR * smoothstep(0.9994, 0.9998, s) * mix(14.0, 5.0, night);
	if (EYEDIR.y > 0.0) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12) * 0.9;
		float d = fbm(p + 3.7);
		float k = smoothstep(1.0 - cover, 1.32 - cover, d + fbm(p * 2.7) * 0.18);
		float thick = fbm(p + 3.7 + sun.xz * 0.16);
		vec3 lit = mix(cloud_lit, cloud_dark, smoothstep(0.35, 0.75, thick));
		lit += LIGHT0_COLOR * pow(s, 10.0) * (1.0 - k) * 0.25;
		c = mix(c, lit, k * smoothstep(0.0, 0.16, EYEDIR.y) * 0.92);
	}
	COLOR = c;
}"
