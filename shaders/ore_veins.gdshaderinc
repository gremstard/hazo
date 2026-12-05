const float ORE_QUARTZ_CELL = 0.28;
const float ORE_PYRITE_CELL = 0.22;
const float ORE_QUARTZ_CUT = 0.78;
const float ORE_PYRITE_CUT = 0.80;

const vec3 ORE_QUARTZ = vec3(1.0, 0.78, 0.90);
const vec3 ORE_PYRITE = vec3(0.80, 0.56, 0.08);

uint ore_hash(ivec3 c, uint seed) {
	uint h = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u) ^ (uint(c.z) * 83492791u) ^ seed;
	h ^= h >> 16u;
	h *= 2146121005u;
	h ^= h >> 15u;
	h *= 2221713035u;
	h ^= h >> 16u;
	return h;
}

float ore_corner(ivec3 c, uint seed) {
	return float(ore_hash(c, seed) & 16777215u) / 16777215.0;
}

float ore_noise(vec3 p, uint seed) {
	vec3 i = floor(p);
	vec3 f = p - i;
	vec3 u = f * f * (3.0 - 2.0 * f);
	ivec3 c = ivec3(i);
	float x00 = mix(ore_corner(c, seed), ore_corner(c + ivec3(1, 0, 0), seed), u.x);
	float x10 = mix(ore_corner(c + ivec3(0, 1, 0), seed), ore_corner(c + ivec3(1, 1, 0), seed), u.x);
	float x01 = mix(ore_corner(c + ivec3(0, 0, 1), seed), ore_corner(c + ivec3(1, 0, 1), seed), u.x);
	float x11 = mix(ore_corner(c + ivec3(0, 1, 1), seed), ore_corner(c + ivec3(1, 1, 1), seed), u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

int ore_at(vec3 world, out float edge) {
	float q = ore_noise(world / ORE_QUARTZ_CELL, 1u);
	if (q > ORE_QUARTZ_CUT) {
		edge = q - ORE_QUARTZ_CUT;
		return 1;
	}
	float y = ore_noise(world / ORE_PYRITE_CELL, 2u);
	if (y > ORE_PYRITE_CUT) {
		edge = y - ORE_PYRITE_CUT;
		return 2;
	}
	edge = 0.0;
	return 0;
}
