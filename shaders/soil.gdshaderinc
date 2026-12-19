const float SOIL_PATCH = 3.2;
const uint SOIL_SEED = 3u;
const float SOIL_COAST_PATCH = 1.8;
const float SOIL_COAST_CLUSTER = 14.0;
const uint SOIL_CLUSTER_SEED = 4u;
const float SOIL_CLUSTER_FROM = 0.40;
const float SOIL_CLUSTER_TO = 0.65;
const float SOIL_COAST_DIRT_BELOW = 0.258;
const float SOIL_COAST_SAND_ABOVE = 0.627;
const float SOIL_GRASS_DIRT_ABOVE = 0.742;
const float SOIL_MOUNT_SOIL_ABOVE = 0.662;
const float SOIL_MOUNT_GRASS_ABOVE = 0.765;

const float SUBSOIL_INDEX = 15.0;

const vec3 SOIL_DIRT = vec3(0.42, 0.30, 0.19);
const vec3 SOIL_GRAVEL = vec3(0.53, 0.51, 0.47);
const vec3 SOIL_TERRACOTTA = vec3(0.72, 0.40, 0.26);

float soil_patch(vec2 xz) {
	return ore_noise(vec3(xz.x / SOIL_PATCH, 0.0, xz.y / SOIL_PATCH), SOIL_SEED);
}

float soil_coast_patch(vec2 xz) {
	float n = ore_noise(vec3(xz.x / SOIL_COAST_PATCH, 0.0, xz.y / SOIL_COAST_PATCH), SOIL_SEED);
	float c = smoothstep(SOIL_CLUSTER_FROM, SOIL_CLUSTER_TO,
			ore_noise(vec3(xz.x / SOIL_COAST_CLUSTER, 0.0, xz.y / SOIL_COAST_CLUSTER), SOIL_CLUSTER_SEED));
	return 0.5 + (n - 0.5) * c;
}

const float SOIL_FADE_M = 2.0;
const float SOIL_FADE_MIN = 0.03;
float soil_blend(float cut, float n, float w) {
	return smoothstep(cut - w, cut + w, n);
}

const float SOIL_STEP = 0.25;
float soil_fade_of(float n, float nx, float nz) {
	return max(length(vec2(nx - n, nz - n)) / SOIL_STEP * SOIL_FADE_M, SOIL_FADE_MIN);
}
