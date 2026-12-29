/* Checks facts about sinf and cosf on every float.
 *
 *   gcc -O2 -fno-builtin -ffp-contract=off -pthread trig_facts.c -lm
 *
 * For each fact it prints how many floats break it and by how much, in
 * units of the last place of the result. Two versions: plain sinf/cosf,
 * and the Ada runtime's Sin/Cos, which return X and 1.0 when |X| is below
 * Sqrt_Epsilon (2**-10 for a digits 6 type) and call sinf/cosf otherwise.
 * The "+- 8 ulp" facts widen the bound by |bound| * 2**-20, which is at
 * least 8 units in the last place of a float near the bound.
 */
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

enum { S_ABS, S_ONE, S_LO3, S_HI5, C_ONE, C_LO2, C_HI4,
       M_SLO3, M_SHI5, M_SLO7, M_CLO2, M_CHI4, M_CLO6, MONO_S, MONO_C, NF };
static const char *names[NF] = {
  "|sin x| <= |x|",
  "|sin x| <= 1",
  "sin a >= a - a^3/6           (a = |x|)",
  "sin a <= a - a^3/6 + a^5/120 (a = |x|)",
  "cos x <= 1",
  "cos x >= 1 - x^2/2",
  "cos x <= 1 - x^2/2 + x^4/24",
  "sin a >= a - a^3/6                     - 8 ulp",
  "sin a <= a - a^3/6 + a^5/120           + 8 ulp",
  "sin a >= a - a^3/6 + a^5/120 - a^7/5040 - 8 ulp",
  "cos x >= 1 - x^2/2                     - 8 ulp",
  "cos x <= 1 - x^2/2 + x^4/24            + 8 ulp",
  "cos x >= 1 - x^2/2 + x^4/24 - x^6/720  - 8 ulp",
  "sin never falls on [-pi/2, pi/2]",
  "cos never rises on [0, pi]",
};

#define NT 8
struct res { uint64_t bad[2][NF]; double worst[2][NF]; float at[2][NF]; };
static struct res R[NT];

static double ulp(float v) {
  float a = fabsf(v);
  return a == 0 ? ldexp(1, -149) : nextafterf(a, INFINITY) - a;
}

static void note(struct res *r, int w, int f, long double over, float v, float x) {
  if (over <= 0) return;
  double u = (double)(over / (long double)ulp(v));
  r->bad[w][f]++;
  if (u > r->worst[w][f]) { r->worst[w][f] = u; r->at[w][f] = x; }
}

#define LOW(b)  ((b) - fabsl(b) * 0x1p-20L)
#define HIGH(b) ((b) + fabsl(b) * 0x1p-20L)

static float ada_sin(float x) { return fabsf(x) < 0x1p-10f ? x : sinf(x); }
static float ada_cos(float x) { return fabsf(x) < 0x1p-10f ? 1.0f : cosf(x); }

static void *run(void *p) {
  int id = (int)(intptr_t)p;
  struct res *r = &R[id];
  const float eps = 0x1p-10f;
  for (uint64_t b = id; b < (1ull << 32); b += NT) {
    uint32_t bits = (uint32_t)b;
    float x;
    memcpy(&x, &bits, 4);
    if (!isfinite(x)) continue;
    float s0 = sinf(x), c0 = cosf(x);
    for (int w = 0; w < 2; w++) {
      float s = s0, c = c0;
      if (w == 1 && fabsf(x) < eps) { s = x; c = 1.0f; }
      long double X = x, a = fabsl(X), t = signbit(x) ? -(long double)s : s;
      long double a2 = a * a, a3 = a2 * a, a5 = a3 * a2, x4 = a2 * a2;
      note(r, w, S_ABS, fabsl((long double)s) - a, s, x);
      note(r, w, S_ONE, fabsl((long double)s) - 1, s, x);
      note(r, w, S_LO3, (a - a3 / 6) - t, s, x);
      note(r, w, S_HI5, t - (a - a3 / 6 + a5 / 120), s, x);
      note(r, w, C_ONE, (long double)c - 1, c, x);
      note(r, w, C_LO2, (1 - a2 / 2) - c, c, x);
      note(r, w, C_HI4, c - (1 - a2 / 2 + x4 / 24), c, x);
      long double a7 = a5 * a2, x6 = x4 * a2;
      note(r, w, M_SLO3, LOW(a - a3 / 6) - t, s, x);
      note(r, w, M_SHI5, t - HIGH(a - a3 / 6 + a5 / 120), s, x);
      note(r, w, M_SLO7, LOW(a - a3 / 6 + a5 / 120 - a7 / 5040) - t, s, x);
      note(r, w, M_CLO2, LOW(1 - a2 / 2) - c, c, x);
      note(r, w, M_CHI4, c - HIGH(1 - a2 / 2 + x4 / 24), c, x);
      note(r, w, M_CLO6, LOW(1 - a2 / 2 + x4 / 24 - x6 / 720) - c, c, x);
      float y = nextafterf(x, INFINITY);
      if (x >= -1.5707963f && y <= 1.5707963f) {
        float sy = w ? ada_sin(y) : sinf(y);
        note(r, w, MONO_S, (long double)s - sy, s, x);
      }
      if (x >= 0 && y <= 3.1415926f) {
        float cy = w ? ada_cos(y) : cosf(y);
        note(r, w, MONO_C, (long double)cy - c, c, x);
      }
    }
  }
  return 0;
}

int main(void) {
  pthread_t th[NT];
  for (int i = 0; i < NT; i++) pthread_create(&th[i], 0, run, (void *)(intptr_t)i);
  for (int i = 0; i < NT; i++) pthread_join(th[i], 0);
  for (int w = 0; w < 2; w++) {
    printf("%s\n", w ? "Ada Sin/Cos" : "plain sinf/cosf");
    for (int f = 0; f < NF; f++) {
      uint64_t n = 0; double m = 0; float at = 0;
      for (int i = 0; i < NT; i++) {
        n += R[i].bad[w][f];
        if (R[i].worst[w][f] > m) { m = R[i].worst[w][f]; at = R[i].at[w][f]; }
      }
      if (n) printf("  %-48s broken by %10llu floats, worst %.3g ulp at x = %a (%g)\n",
                    names[f], (unsigned long long)n, m, at, at);
      else   printf("  %-48s holds on every float\n", names[f]);
    }
  }
  return 0;
}
