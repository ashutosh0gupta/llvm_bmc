/* Checks facts about atanf on every float.
 *
 *   gcc -O2 -fno-builtin -ffp-contract=off -pthread atan_facts.c -lm
 *
 * ranges.cpp uses them for atanf: NaN only for a NaN x, the sign of x,
 * |atan x| <= |x| and |atan x| <= P, the float nearest pi/2. It prints how
 * many floats break each fact.
 */
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

enum { NAN_IFF, SIGN, BELOW_X, BELOW_P, NF };
static const char *names[NF] = {
  "atan x is NaN exactly when x is",
  "atan x has the sign of x (zero for a zero)",
  "|atan x| <= |x|",
  "|atan x| <= P (0x1.921fb6p+0)",
};

#define NT 8
static uint64_t bad[NT][NF];
static float at[NT][NF];

static void *run(void *arg) {
  int id = (int)(intptr_t)arg;
  const float p = 0x1.921fb6p+0f;
  for (uint64_t b = id; b < (1ull << 32); b += NT) {
    uint32_t u = (uint32_t)b;
    float x;
    memcpy(&x, &u, 4);
    float y = atanf(x);
    int fail[NF] = {0};
    fail[NAN_IFF] = isnan(x) != isnan(y);
    if (!isnan(x)) {
      fail[SIGN] = x > 0 ? !(y >= 0) : x < 0 ? !(y <= 0) : y != 0;
      fail[BELOW_X] = !(fabsf(y) <= fabsf(x));
      fail[BELOW_P] = !(fabsf(y) <= p);
    }
    for (int f = 0; f < NF; f++)
      if (fail[f] && bad[id][f]++ == 0)
        at[id][f] = x;
  }
  return 0;
}

int main(void) {
  pthread_t th[NT];
  for (int i = 0; i < NT; i++) pthread_create(&th[i], 0, run, (void *)(intptr_t)i);
  for (int i = 0; i < NT; i++) pthread_join(th[i], 0);
  for (int f = 0; f < NF; f++) {
    uint64_t n = 0;
    float x = 0;
    for (int i = 0; i < NT; i++) {
      if (bad[i][f] && n == 0)
        x = at[i][f];
      n += bad[i][f];
    }
    if (n)
      printf("%-45s broken by %llu floats, e.g. %a\n", names[f], (unsigned long long)n, x);
    else
      printf("%-45s holds on every float\n", names[f]);
  }
  return 0;
}
