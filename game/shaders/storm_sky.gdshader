shader_type sky;
// Dark-fantasy storm sky (docs/art/world_mood.png): heavy drifting clouds, a haloed moon
// behind a gap, a warm-to-sickly-green horizon glow, and lightning lighting clouds from inside.
// Driven by scripts/world/atmosphere.gd. The cubemap pass (used for lighting) stays cheap.

uniform vec3 zenith_color : source_color = vec3(0.02, 0.02, 0.035);
uniform vec3 cloud_shadow : source_color = vec3(0.045, 0.045, 0.06);
uniform vec3 cloud_lit : source_color = vec3(0.34, 0.34, 0.4);
uniform vec3 horizon_warm : source_color = vec3(0.62, 0.45, 0.24);
uniform vec3 horizon_sick : source_color = vec3(0.32, 0.48, 0.28);
uniform vec3 ground_color : source_color = vec3(0.025, 0.03, 0.025);
uniform vec3 moon_dir = vec3(0.3, 0.55, -0.78);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.68;
uniform float cloud_speed = 0.006;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_dir = vec3(0.6, 0.25, -0.75);
uniform vec3 flash_color : source_color = vec3(0.75, 0.7, 1.0);
// Distant silhouettes on the horizon (0 = none).
uniform float skyline : hint_range(0.0, 1.0) = 0.0;    // ruined city blocks, a few lit windows
uniform float treeline : hint_range(0.0, 1.0) = 0.0;   // dead, jagged forest
uniform vec3 silhouette_color : source_color = vec3(0.018, 0.02, 0.022);
// The Spire: the Ascendancy's tower, always on the horizon somewhere.
uniform float spire : hint_range(0.0, 1.0) = 1.0;
uniform float spire_azimuth = 0.0;                      // radians, atan(x, z) of its direction
uniform float spire_height = 0.5;                       // elevation of its tip (EYEDIR.y)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 m = normalize(moon_dir);

	// Horizon glow: warm toward the moon, sickly green away from it.
	vec3 flat_dir = normalize(vec3(d.x, 0.0, d.z) + vec3(1e-4));
	vec3 moon_flat = normalize(vec3(m.x, 0.0, m.z));
	float side = dot(flat_dir, moon_flat) * 0.5 + 0.5;
	vec3 horizon = mix(horizon_sick, horizon_warm, smoothstep(0.25, 0.95, side));
	float band = exp(-max(h, 0.0) * 14.0);
	vec3 col = mix(zenith_color, horizon * 0.55, band);

	if (AT_CUBEMAP_PASS) {   // lighting/reflections only need the broad gradient
		COLOR = h < 0.0 ? mix(horizon * 0.25, ground_color, clamp(-h * 4.0, 0.0, 1.0))
				: col + cloud_lit * 0.06 + flash_color * flash * 0.3;
	} else if (h < 0.0) {
		COLOR = mix(horizon * 0.3, ground_color, clamp(-h * 6.0, 0.0, 1.0));
	} else {
		// Moon disc and halo ring.
		float md = dot(d, m);
		float ang = acos(clamp(md, -1.0, 1.0));
		float moon = smoothstep(0.035, 0.03, ang);
		float ring = exp(-pow((ang - 0.1) / 0.018, 2.0)) * 0.45;
		float glow = pow(max(md, 0.0), 80.0) * 0.6;
		vec3 sky_col = col + vec3(0.85, 0.9, 1.0) * (moon * 0.9 + ring + glow);

		// Clouds on a flat layer, domain-warped so they billow and drift.
		vec2 uv = d.xz / (h + 0.12) * 1.3;
		float t = TIME * cloud_speed;
		vec2 warp = vec2(fbm(uv * 0.6 + t), fbm(uv * 0.6 - t + 5.2));
		float c = fbm(uv + warp * 1.6 + vec2(t * 2.0, t));
		float cover = smoothstep(0.85 - cloud_cover, 1.25 - cloud_cover, c);
		// Thin cloud edges catch the moonlight.
		float edge = smoothstep(0.0, 0.3, cover) * (1.0 - smoothstep(0.4, 0.85, cover));
		float moonlit = pow(max(md, 0.0), 5.0);
		vec3 cloud = cloud_shadow + cloud_lit * edge * (0.12 + 1.6 * moonlit);
		cloud = mix(cloud, horizon * 0.3, band * 0.6);
		col = mix(sky_col, cloud, cover * 0.97);

		// Lightning glows inside the clouds around flash_dir.
		float fd = max(dot(d, normalize(flash_dir)), 0.0);
		col += flash_color * flash * (pow(fd, 10.0) * 1.6 * (0.3 + cover) + 0.06);

		col = mix(col, horizon * 0.45, band * 0.45);

		// Horizon silhouettes, softened by the haze.
		float az = atan(d.x, d.z);
		vec3 sil = mix(silhouette_color, horizon * 0.22, 0.35);
		float city_cell = floor(az * 45.0);
		float city_h = (0.008 + hash(vec2(city_cell, 3.0)) * 0.055) * skyline;
		if (h < city_h) {
			col = sil;
			vec2 wcell = floor(vec2(az * 900.0, h * 500.0));
			if (hash(wcell) > 0.993) {
				col += vec3(0.25, 0.8, 0.7) * 0.6;
			}
		}
		float tree_h = (fbm(vec2(az * 10.0, 1.0)) * 0.04 + pow(noise(vec2(az * 140.0, 2.0)), 6.0) * 0.07) * treeline;
		if (h < tree_h) {
			col = sil;
		}

		// The Spire: a tapering black needle with glowing seams and a blinking beacon.
		float daz = abs(mod(az - spire_azimuth + PI, TAU) - PI);
		float k = clamp(h / spire_height, 0.0, 1.0);
		float half_w = mix(0.03, 0.003, pow(k, 0.7)) * spire;
		if (h < spire_height && daz < half_w) {
			col = silhouette_color * 0.6;
			float seam = smoothstep(0.0012, 0.0, daz) + step(0.97, fract(h * 22.0)) * 0.6;
			col += vec3(0.9, 0.12, 0.1) * seam * 0.8 * (0.7 + 0.3 * sin(TIME * 1.5 + h * 40.0));
		}
		vec2 tip = vec2(daz, (h - spire_height) * 1.0);
		float beacon = exp(-dot(tip, tip) / 0.00002) * (0.5 + 0.5 * step(0.5, fract(TIME * 0.7)));
		float tip_glow = exp(-length(tip) * 40.0) * 0.35;
		col += vec3(1.0, 0.15, 0.1) * (beacon * 3.0 + tip_glow) * spire;

		COLOR = col;
	}
}
