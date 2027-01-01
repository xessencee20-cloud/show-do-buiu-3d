class_name StudioFx
extends RefCounted

## Peças visuais compartilhadas do estúdio: malhas arredondadas, shaders do piso, paredes, telões e feixes de luz.

const GOLD := Color("#ffc83d")
const BLUE := Color("#3d7bff")
const CYAN := Color("#4cc9f0")
const NAVY := Color("#0a1024")

static var _box_cache: Dictionary = {}


## Caixa com cantos arredondados de verdade (as caixas retas deixavam o cenário com cara de protótipo).
static func rounded_box(size: Vector3, radius: float = 0.04, seg: int = 4) -> ArrayMesh:
	var key := "%s|%.3f|%d" % [size, radius, seg]
	if _box_cache.has(key):
		return _box_cache[key]
	var r: float = minf(radius, minf(size.x, minf(size.y, size.z)) * 0.499)
	var inner := size * 0.5 - Vector3.ONE * r
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var n: int = seg * 2 + 2
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.BACK, Vector3.LEFT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for f in faces:
		var base := verts.size()
		for iy in range(n):
			for ix in range(n):
				var a := _edge_coord(ix, seg)
				var b := _edge_coord(iy, seg)
				var dir: Vector3 = (f[0] + f[1] * tan(b.y) + f[2] * tan(a.y)).normalized()
				var corner: Vector3 = f[0] + f[1] * b.x + f[2] * a.x
				verts.append(Vector3(corner.x * inner.x, corner.y * inner.y, corner.z * inner.z) + dir * r)
				norms.append(dir)
		for iy in range(n - 1):
			for ix in range(n - 1):
				var p := base + iy * n + ix
				idx.append_array([p, p + n, p + 1, p + 1, p + n, p + n + 1])
	# garante orientação correta das faces
	for t in range(0, idx.size(), 3):
		var c := (verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]])
		if c.dot(norms[idx[t]]) > 0.0:
			var tmp := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = tmp
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_box_cache[key] = mesh
	return mesh


static func _edge_coord(i: int, seg: int) -> Vector2:
	# x = lado (-1/+1) do miolo reto; y = ângulo do arredondamento
	if i <= seg:
		return Vector2(-1.0, -PI * 0.25 * (1.0 - float(i) / float(seg)))
	return Vector2(1.0, PI * 0.25 * float(i - seg - 1) / float(seg))


static func part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


static func cylinder(r_top: float, r_bot: float, h: float, segs: int = 48) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c


static func ring(radius: float, thick: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = radius - thick
	t.outer_radius = radius + thick
	t.rings = 96
	t.ring_segments = 10
	return t


static func shader_mat(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## Piso de LED preto brilhante: anéis finos, raios e uma onda de luz que sai do palco.
const FLOOR := """
shader_type spatial;
uniform vec3 accent : source_color = vec3(0.24, 0.48, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.2);
uniform float power = 1.0;
varying vec3 wp;
float line(float d, float w) { return smoothstep(w + fwidth(d) * 1.5, w, abs(d)); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz - vec2(0.0, -0.35);
	float r = length(p);
	float a = atan(p.x, p.y);
	float sector = abs(fract(a / 6.28318 * 36.0) - 0.5) * 2.0;
	float ray = smoothstep(0.90, 0.97, sector) * smoothstep(3.95, 4.3, r) * smoothstep(8.6, 5.2, r);
	float wave = pow(0.5 + 0.5 * sin(r * 1.7 - TIME * 1.9), 6.0);
	float rings = line(r - 4.02, 0.018) + 0.7 * line(r - 8.35, 0.014);
	float tile = max(line(fract(r * 0.9) - 0.5, 0.006), line((fract(a / 6.28318 * 24.0) - 0.5) * r * 0.26, 0.005)) * smoothstep(17.0, 9.0, r);
	float runway = smoothstep(1.15, 1.1, abs(wp.x - 0.1)) * step(2.9, wp.z) * smoothstep(7.4, 5.0, wp.z);
	float chev = smoothstep(0.42, 0.5, abs(fract(wp.z * 1.5 + abs(wp.x - 0.1) * 0.7 + TIME * 0.55) - 0.5));
	ALBEDO = vec3(0.012, 0.018, 0.045) + vec3(0.01, 0.014, 0.03) * tile;
	METALLIC = 0.35;
	ROUGHNESS = 0.14 + 0.10 * tile;
	SPECULAR = 0.6;
	EMISSION = power * (accent * (ray * (0.10 + 0.85 * wave) + tile * 0.04 + runway * chev * 0.55) + gold * rings * 1.7);
}
"""

## Tampo do palco: estrela radial discreta com brilho respirando.
const DAIS := """
shader_type spatial;
uniform vec3 accent : source_color = vec3(0.24, 0.48, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.2);
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float r = length(lp.xz);
	float a = atan(lp.x, lp.z);
	float top = step(0.7, ln.y);
	float star = pow(abs(cos(a * 8.0)), 24.0) * smoothstep(0.35, 1.0, r) * smoothstep(2.95, 1.6, r);
	float ring = smoothstep(0.016, 0.006, abs(r - 2.35)) + smoothstep(0.012, 0.004, abs(r - 0.95));
	float pulse = 0.75 + 0.25 * sin(TIME * 1.3);
	ALBEDO = mix(vec3(0.018, 0.026, 0.07), vec3(0.03, 0.05, 0.14), star * top);
	METALLIC = 0.45;
	ROUGHNESS = 0.16;
	EMISSION = top * (accent * star * 0.22 * pulse + gold * ring * 0.9);
}
"""

## Parede do estúdio: ripas verticais de LED com luz correndo.
const WALL := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 accent : source_color = vec3(0.24, 0.48, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.2);
void fragment() {
	float n = 132.0;
	float u = UV.x * n;
	float id = floor(u);
	float f = abs(fract(u) - 0.5);
	float h = 1.0 - UV.y * 2.0;
	float slat = smoothstep(0.34, 0.30, f);
	float led = smoothstep(0.055, 0.035, f);
	float rnd = fract(sin(id * 12.9898) * 43758.5453);
	float run = smoothstep(0.24, 0.0, abs(fract(TIME * (0.05 + rnd * 0.05) + rnd) * 1.6 - 0.2 - (1.0 - UV.y * 2.0)));
	float foot = smoothstep(0.75, 0.0, h);
	vec3 col = mix(accent, accent * vec3(0.55, 0.35, 1.15), rnd);
	ALBEDO = mix(vec3(0.008, 0.011, 0.03), vec3(0.028, 0.038, 0.09), slat);
	ROUGHNESS = 0.6;
	EMISSION = led * (col * (0.10 + run * 1.3 + foot * 0.25)) + slat * col * foot * 0.035;
}
"""

## Telões laterais com losangos em movimento.
const SCREEN := """
shader_type spatial;
render_mode unshaded;
uniform vec3 accent : source_color = vec3(0.24, 0.48, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.2);
void fragment() {
	vec2 p = UV * vec2(9.0, 2.2);
	float d = abs(fract(p.x + TIME * 0.12) - 0.5) + abs(fract(p.y) - 0.5);
	float edge = smoothstep(0.05, 0.0, abs(d - 0.45));
	float fill = smoothstep(0.34, 0.0, d) * (0.5 + 0.5 * sin(TIME * 1.1 + floor(p.x + TIME * 0.12) * 1.7));
	vec3 bg = mix(accent * 0.10, accent * 0.35, UV.x * (1.0 - UV.x) * 4.0);
	ALBEDO = bg + accent * edge * 0.5 + gold * fill * 0.35;
}
"""

## Feixe de holofote: cone aditivo que some nas bordas e na ponta.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.6, 1.0);
uniform float strength = 0.16;
varying float along;
void vertex() { along = UV.y * 2.0; }
void fragment() {
	float facing = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	float fade = pow(clamp(1.0 - along, 0.0, 1.0), 1.5);
	ALBEDO = tint;
	ALPHA = facing * fade * strength;
}
"""

## Luzinhas de celular na plateia.
const PHONES := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying float tw;
void vertex() {
	float id = float(INSTANCE_ID);
	tw = smoothstep(0.35, 1.0, sin(TIME * (0.6 + fract(id * 0.37)) + id * 2.1));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.75, 0.87, 1.0);
	ALPHA = pow(clamp(1.0 - d, 0.0, 1.0), 2.5) * tw * 0.9;
}
"""

## Fundo animado do telão principal (canvas).
const LED_BG := """
shader_type canvas_item;
uniform vec3 accent : source_color = vec3(0.24, 0.48, 1.0);
void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - 0.5) * vec2(3.0, 1.0);
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(0.5 + 0.5 * sin(a * 18.0 + TIME * 0.25), 5.0) * smoothstep(0.1, 1.5, r);
	float vign = smoothstep(1.75, 0.15, r);
	vec2 g = fract(uv * vec2(96.0, 32.0)) - 0.5;
	float dots = smoothstep(0.20, 0.08, length(g)) * (0.5 + 0.5 * sin(TIME * 1.4 - r * 6.0));
	vec3 base = mix(vec3(0.010, 0.016, 0.05), accent * 0.34 + vec3(0.01, 0.02, 0.08), vign);
	COLOR = vec4(base + accent * rays * 0.16 * vign + accent * dots * 0.10, 1.0);
}
"""
