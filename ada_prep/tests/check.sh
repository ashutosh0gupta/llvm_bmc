#!/usr/bin/bash
#
# Checks ada_prep against llvmbmc on its own. Light: about two minutes.
#
#   ./ada_prep/tests/check.sh            # passes "all"
#   PASSES="-p inline -p sroa" ./ada_prep/tests/check.sh
#
# 1. Small cases are solved both ways; the answer has to match the expected
#    line in the file, from the .adb and from the ada_prep .ll alike.
# 2. The slow cases are only translated (--smt-only): number of checks, how
#    many of them are not trivially true (z3 simplify), and how many memory
#    writes the formula has. Nothing is solved.

cd "$(dirname "$0")/../.." || exit 1
PREP=ada_prep/ada_prep
TOOL=./llvmbmc
Z3=build/z3/buildr/z3
PASSES=${PASSES:--p all}
W=$(mktemp -d /tmp/adaprep_check.XXXX)
D=benchmark/ada_src
T=ada_prep/tests
[ -x $PREP ] || { echo "build ada_prep first (make -C ada_prep)"; exit 1; }

cat > $W/simplify.py <<'E'
import re, sys
src, out = sys.argv[1], sys.argv[2]
L = open(src).read().split('\n')
i = next(k for k, l in enumerate(L) if l.strip() == '(check-sat)')
base = '\n'.join(L[:i]).replace('(assert and)', '(assert true)')
base = re.sub(r'(?<![|\w/])(/tmp/[^\s()|]+)', r'|\1|', base)
open(out, 'w').write(base + '\n(apply (then simplify propagate-values simplify))\n')
E

verdict() { grep -aoE 'VERIFICATION_[A-Z]+|Error - .*' "$1" | tail -1 | sed 's/VERIFICATION_//'; }

solve() {   # name file entry bounds flags...
  local n=$1 src=$2 f=$3 bc=$4; shift 4
  local d=$W/solve.$n; mkdir -p $d
  local want; want=$(grep -m1 -oP '(?<=expected: )\w+' $src)
  local u; u=$(grep -m1 -oP '(?<=unwind: )\d+' $src); u=${u:-1}
  $PREP -f $f $PASSES $bc -u $u -o $d/prog.ll $src 2>$d/prep.err || { echo "$n: ada_prep failed"; return; }
  timeout 100 $TOOL -f $f "$@" -u $u -o $d/ $src > $d/adb.log 2>&1
  timeout 100 $TOOL -f $f "$@" -u $u -o $d/ $d/prog.ll > $d/prep.log 2>&1
  local a b; a=$(verdict $d/adb.log); b=$(verdict $d/prep.log)
  # failure calls ada_prep left; a case that can fail must keep one
  local left; left=$(grep -cE 'call void @(system__assertions__raise_assert_failure|__assert_fail|__gnat_rcheck_|__gnat_raise_exception)' $d/prog.ll)
  local s=ok
  if [ "$b" != "$want" ]; then
    if [ -z "$b" ] && [ "$want" = FAILED ] && [ "$left" -gt 0 ]; then s="ok, no answer but the failure is kept"; else s=WRONG; fi
  fi
  [ "$want" = FAILED ] && [ "$left" = 0 ] && s="WRONG, no failure left"
  [ "$a" = "$want" ] || s="$s (adb itself: ${a:-none})"
  printf '  %-17s expected %-10s adb %-10s prep %-10s left %2s  %s\n' $n "$want" "${a:-none}" "${b:-none}" "$left" "$s"
}

size() {    # name entry unwind bounds flags...
  local n=$1 f=$2 u=$3 bc=$4; shift 4
  local line="  $(printf '%-19s' $n)"
  for t in adb prep; do
    local d=$W/size.$n.$t; mkdir -p $d
    if [ $t = adb ]; then $PREP -f $f -p none -o $d/prog.ll $D/$n.adb 2>/dev/null
    else $PREP -f $f $PASSES $bc -u $u -o $d/prog.ll $D/$n.adb 2>$d/prep.err; fi
    timeout 100 $TOOL -f $f --smt-only "$@" -u $u -o $d/ $d/prog.ll > $d/log 2>&1
    if [ ! -s $d/test.smt2 ]; then line="$line | $t: $(grep -aoE 'Error - [^(]*' $d/log | head -1)"; continue; fi
    python3 $W/simplify.py $d/test.smt2 $d/s.smt2
    local c tr m
    c=$(grep -c '^(declare-fun spec_' $d/test.smt2)
    tr=$(timeout 60 $Z3 $d/s.smt2 2>&1 | grep -oE '\(not spec_[0-9]+\)' | sort -u | wc -l)
    m=$(grep -oE '\(store ' $d/test.smt2 | wc -l)
    line="$line | $t: $(printf '%4s checks %4s real %5s writes' $c $((c-tr)) $m)"
  done
  echo "$line"
}

F="-b -n -l --memory-granularity 8"
echo "solved both ways ($PASSES)"
for n in sin1 sin1_neg sin2_neg fp1 fp1_neg fp2; do
  solve $n $D/$n.adb _ada_$n --bounds-check $F &
done
for n in $(cd $T && ls table_*.adb unroll_*.adb | sed 's/\.adb$//'); do
  solve $n $T/$n.adb ${n}__run --bounds-check $F &
done
wait
for n in $(cd $T && ls range_*.adb | sed 's/\.adb$//'); do
  solve $n $T/$n.adb ${n}__run --bounds-check $F &
  [ $(jobs -r | wc -l) -ge 8 ] && wait -n
done
wait

echo "translated only (real = not trivially true)"
size big1_lookup big1_lookup__run 3 --bounds-check $F &
size big2_major big2_major__run 5 --bounds-check $F &
size big3_rates big3_rates__run 3 --bounds-check $F &
wait
for n in call1_liftoff call2_known call3_climb call4_midflight call4_midflight_neg; do
  size $n ${n}__run 2 "" -b --memory-granularity 8 &
done
wait
echo "work files in $W"
