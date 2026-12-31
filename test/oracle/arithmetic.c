// The same as test/programs/arithmetic.iyi with this computer's own instructions:
//   cc -O1 -ffp-contract=off arithmetic.c -o arithmetic && ./arithmetic
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
typedef uint64_t u64;
static u64 state = 0x9e3779b97f4a7c15u;
static u64 next(void) { u64 x = state; x ^= x << 13; x ^= x >> 7; x ^= x << 17; return state = x; }
static u64 expo(u64 bits, u64 e) { return (bits & 0x800fffffffffffffu) | (e & 0x7ff) << 52; }
static u64 bits(double d) { u64 b; memcpy(&b, &d, 8); return b; }
static double dbl(u64 b) { double d; memcpy(&d, &b, 8); return d; }
static float flt(uint32_t b) { float f; memcpy(&f, &b, 4); return f; }
static void take(u64 *h, u64 b) { u64 m = (*h ^ b) * 0x100000001b3u; *h = m ^ m >> 29; }
static void td(u64 *h, double d) { take(h, d != d ? 0x7ff8000000000000u : bits(d)); }
static void tf(u64 *h, float f) { uint32_t b; memcpy(&b, &f, 4); take(h, f != f ? 0x7fc00000u : b); }
static void tb(u64 *h, int yes) { take(h, yes ? 1 : 2); }
int main(void) {
  u64 s[5]; for (int k = 0; k < 5; k++) s[k] = 0xcbf29ce484222325u;
  u64 *D = s, *S = s + 1, *O = s + 2, *W = s + 3, *V = s + 4;
  for (int i = 0; i < 20000; i++) {
    u64 a = next(), b = next(), c = next(), e = a >> 52 & 0x7ff;
    switch (i & 7) {
    case 1: b = expo(b, e + (c & 127) - 63); break;
    case 2: a = expo(a, c & 1); b = expo(b, c >> 1 & 3); break;
    case 3: a = bits((double)(a & 0xffff)); b = bits((double)(b & 0xff)); break;
    case 4: b = (a ^ 1ull << 63) + (c & 7); break;
    case 5: a = expo(a, 0x7fc + (c & 3)); b = expo(b, 0x3fd + (c >> 2 & 3)); break;
    case 6: a &= 0xffffffff00000000u; b = expo(b & 0xfff0000000000007u, e + (c & 63) - 31); break;
    case 7: a = expo(a, 0x3f0 + (c & 0x3f) + (c >> 6 & 0x1f)); b = expo(b, 0x3f0 + (c >> 12 & 0x3f)); break;
    }
    double p = dbl(a), q = dbl(b);
    td(D, p + q); td(D, p - q); td(D, p * q); td(D, p / q);
    tb(O, p < q); tb(O, p <= q); tb(O, p == q); tb(O, p != q); tb(O, p > q); tb(O, p >= q);
    float x = flt((uint32_t)(a >> 32)), y = flt((uint32_t)(b >> 29));
    tf(S, x + y); tf(S, x - y); tf(S, x * y); tf(S, x / y); td(S, (double)x); tf(S, (float)p);
    tb(O, x < y); tb(O, x >= y); tb(O, x == y);
    u64 n = a >> (i >> 3 & 63); int64_t g = (int64_t)n;
    td(W, (double)n); td(W, (double)g); td(W, (double)(uint32_t)n); td(W, (double)(int32_t)n);
    if (fabs(p) < 9.0e18) { take(W, (u64)(int64_t)p); take(W, (u64)fabs(p)); }
    if (fabs(p) < 2.0e9) take(W, (u64)(int64_t)(int32_t)p);
    u64 m = b >> (i >> 4 & 63);
    if (m) {
      take(V, n / m); take(V, n % m);
      if (m != ~0ull) { take(V, (u64)(g / (int64_t)m)); take(V, (u64)(g % (int64_t)m)); }
    }
  }
  for (int k = 0; k < 5; k++) printf("%llu\n", (unsigned long long)s[k]);
}
