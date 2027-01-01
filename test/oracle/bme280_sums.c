// The sums of test/programs/bme280.iyi, by Bosch's own driver: see bme280.sh.
#include <stdio.h>
#include "bme280.c"
static uint8_t reg[256];
static uint32_t state = 2463534242u;
static uint32_t next(void) { state ^= state << 13; state ^= state >> 17; return state ^= state << 5; }
static void word(int r, int middle) {
  int far = middle < 0 ? -middle : middle;
  int v = middle + (int)(next() % (uint32_t)(far / 8 + 1)) - far / 16;
  reg[r] = (uint8_t)v; reg[r + 1] = (uint8_t)(v >> 8);
}
static void another_sensor(void) {
  static const int middle[] = {27504, 26435, -1000, 36477, -10685, 3024, 2855, 140, -7, 15500, -14600, 6000};
  for (int i = 0; i < 12; i++) word(0x88 + 2 * i, middle[i]);
  reg[0xa1] = 75; word(0xe1, 362); reg[0xe3] = 0;
  int h4 = 313 + (int)(next() % 32), h5 = 50 - (int)(next() % 100);
  reg[0xe4] = (uint8_t)(h4 >> 4); reg[0xe5] = (uint8_t)((h4 & 15) | (h5 & 15) << 4); reg[0xe6] = (uint8_t)(h5 >> 4);
  reg[0xe7] = (uint8_t)(30 - (int)(next() % 60));
}
static void another_measurement(void) {
  for (int i = 0; i < 8; i++) reg[0xf7 + i] = (uint8_t)next();
  reg[0xf7] = (uint8_t)(32 + next() % 128);
  if (next() & 1) reg[0xfa] = 0x7f;
}
static uint32_t sum(uint32_t s, uint32_t n) { return (s ^ n) * 16777619u; }
int main(void) {
  uint32_t t = 2166136261u, h = t, p = t;
  for (int i = 0; i < 300; i++) {
    struct bme280_dev dev = {0}; struct bme280_uncomp_data raw; struct bme280_data out;
    another_sensor(); another_measurement();
    parse_temp_press_calib_data(reg + 0x88, &dev); parse_humidity_calib_data(reg + 0xe1, &dev);
    parse_sensor_data(reg + 0xf7, &raw);
    bme280_compensate_data(BME280_ALL, &raw, &out, &dev.calib_data);
    t = sum(t, (uint32_t)out.temperature); h = sum(h, out.humidity); p = sum(p, out.pressure);
  }
  printf("%u\n%u\n%u\n", t, h, p);
}
