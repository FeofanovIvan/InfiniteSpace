shader_type canvas_item;

uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 focus = vec2(0.5, 0.5);
uniform float crop_height : hint_range(0.08, 1.0) = 0.25;
uniform float page_aspect = 0.707;
uniform float viewport_aspect = 1.7777778;
uniform float exposure : hint_range(0.5, 1.5) = 1.0;

// MIKA_DIRECTOR_P02_V1: optional optical presentation, off for every other page.
uniform bool director_enabled = false;
uniform vec2 director_focus_a = vec2(0.5);
uniform float director_crop_a = 0.25;
uniform vec2 director_focus_b = vec2(0.5);
uniform float director_crop_b = 0.25;
uniform float director_mix = 0.0;
vec2 director_uv(vec2 screen_uv, vec2 center, float height) {
    float h = clamp(height, 0.001, min(1.0, page_aspect / max(viewport_aspect, 0.001)));
    vec2 extent = vec2(h * viewport_aspect / max(page_aspect, 0.001), h);
    vec2 c = clamp(center, extent * 0.5, vec2(1.0) - extent * 0.5);
    return c + (screen_uv - vec2(0.5)) * extent;
}

void fragment() {
	float safe_page_aspect = max(page_aspect, 0.001);
	float crop_width = crop_height * viewport_aspect / safe_page_aspect;
	vec2 crop_size = vec2(crop_width, crop_height);
	vec2 limited_focus = clamp(focus, crop_size * 0.5, vec2(1.0) - crop_size * 0.5);
	vec2 page_uv = limited_focus + (UV - vec2(0.5)) * crop_size;
	vec4 sampled;
    if (director_enabled) {
        sampled = texture(artwork, director_uv(UV, director_focus_a, director_crop_a));
        if (director_mix > 0.0001) {
            vec4 second = texture(artwork, director_uv(UV, director_focus_b, director_crop_b));
            sampled = mix(sampled, second, clamp(director_mix, 0.0, 1.0));
        }
    } else {
        sampled = texture(artwork, page_uv);
    }
	COLOR = vec4(sampled.rgb * exposure, sampled.a);
}
