const float SOIL_PATCH = 3.2;
const uint SOIL_SEED = 3u;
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

float soil_step(float cut, float n) {
	return smoothstep(cut - 0.006, cut + 0.006, n);
}
