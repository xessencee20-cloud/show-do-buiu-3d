class_name FaceFx
extends RefCounted
## Rosto dos bonecos: piscar de olhos e boca mexendo ao falar.
## A textura de cada boneco traz um recorte com os olhos fechados e outro com a boca aberta;
## o shader só troca de recorte, sem malha extra. Medidas geradas por tools/bonecos_fofinhos/make.py.

# nome: [área dos olhos (x, y, l, a), deslocamento até os olhos fechados, área da boca, deslocamento até a boca aberta]
const FACES := {
	"buiu": [Vector4(0.07545, 0.28413, 0.13393, 0.11439), Vector2(0.78467, -0.27798), Vector4(0.11071, 0.39207, 0.06250, 0.08303), Vector2(0.74940, -0.20756)],
	"windust": [Vector4(0.08125, 0.26568, 0.12589, 0.11439), Vector2(0.77887, -0.25953), Vector4(0.11071, 0.38469, 0.06250, 0.08303), Vector2(0.74940, -0.20018)],
	"essency": [Vector4(0.08214, 0.23616, 0.12143, 0.11439), Vector2(0.77798, -0.23001), Vector4(0.11161, 0.33764, 0.06250, 0.08303), Vector2(0.74851, -0.15314)],
	"juju": [Vector4(0.07991, 0.24723, 0.13095, 0.11439), Vector2(0.78021, -0.24108), Vector4(0.10982, 0.35055, 0.06250, 0.08303), Vector2(0.75030, -0.16605)],
	"nynxy": [Vector4(0.07991, 0.19004, 0.12560, 0.11439), Vector2(0.78021, -0.18389), Vector4(0.11161, 0.29244, 0.06250, 0.08303), Vector2(0.74851, -0.10793)],
	"remix": [Vector4(0.07857, 0.23616, 0.12857, 0.11439), Vector2(0.78155, -0.23001), Vector4(0.11161, 0.33764, 0.06250, 0.08303), Vector2(0.74851, -0.15314)],
	"fainho": [Vector4(0.08259, 0.32749, 0.12083, 0.11439), Vector2(0.77753, -0.32134), Vector4(0.11205, 0.42251, 0.06250, 0.08303), Vector2(0.74807, -0.23801)],
}

const CODE := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 eye; uniform vec2 eye_d; uniform vec4 mouth; uniform vec2 mouth_d;
uniform float blink = 0.0; uniform float talk = 0.0;
bool inside(vec2 p, vec4 r) { return p.x > r.x && p.y > r.y && p.x < r.x + r.z && p.y < r.y + r.w; }
void fragment() {
	vec2 dx = dFdx(UV); vec2 dy = dFdy(UV); vec2 uv = UV;
	if (blink > 0.5 && inside(UV, eye)) uv += eye_d;
	else if (talk > 0.5 && inside(UV, mouth)) uv += mouth_d;
	ALBEDO = textureGrad(tex, uv, dx, dy).rgb;
	// luz de preenchimento: rosto legível mesmo com os refletores vindo de cima
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.10, 1.0), 0.30));
	EMISSION = ALBEDO * 0.13;
	ROUGHNESS = 0.62; METALLIC = 0.0; SPECULAR = 0.34; RIM = 0.12; RIM_TINT = 0.6;
}
"""

static var _shader: Shader


static func material_for(path: String, tex: Texture2D) -> ShaderMaterial:
	var key := path.get_file().get_basename()
	if not FACES.has(key) or tex == null:
		return null
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var f: Array = FACES[key]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("eye", f[0])
	m.set_shader_parameter("eye_d", f[1])
	m.set_shader_parameter("mouth", f[2])
	m.set_shader_parameter("mouth_d", f[3])
	return m


## Atualiza piscada e fala. Cada boneco pisca no próprio ritmo.
static func update(actor: Dictionary, delta: float) -> void:
	var m: ShaderMaterial = actor.get("face_mat", null)
	if m == null:
		return
	var t: float = float(actor.get("blink_t", randf_range(0.5, 4.0))) - delta
	if t < -0.13:
		t = 0.22 if randf() < 0.15 else randf_range(2.2, 5.2)
	actor["blink_t"] = t
	var b: float = 1.0 if t < 0.0 else 0.0
	if b != float(actor.get("blink_v", -1.0)):
		actor["blink_v"] = b
		m.set_shader_parameter("blink", b)
	var k: float = 0.0
	if bool(actor.get("is_talking", false)):
		var s: float = float(Time.get_ticks_msec()) * 0.001
		k = 1.0 if sin(s * 17.0) + 0.7 * sin(s * 29.0 + 1.3) > 0.1 else 0.0
	if k != float(actor.get("talk_v", -1.0)):
		actor["talk_v"] = k
		m.set_shader_parameter("talk", k)
