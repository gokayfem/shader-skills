// Shared grid layout for the 64x32x32 discretized sparse-volume scene (65x33x33 sample lattice + 16x8x8 brick majorants).
const ivec3 GRID_CELLS = ivec3(64, 32, 32);
const ivec3 SAMPLE_DIMS = ivec3(65, 33, 33);
const int BRICK_SIZE = 4;
const int SAMPLE_SLICES_PER_ROW = 7; // 7 * 65 = 455 px wide, ceil(33/7) * 33 = 165 px tall
const int BRICK_SLICES_PER_ROW = 8;  // 8 * 16 = 128 px wide, ceil(8/8) * 8 = 8 px tall
const int BRICK_Y_OFFSET = 165;
const float VOL_REF_TIME = 1.2;
