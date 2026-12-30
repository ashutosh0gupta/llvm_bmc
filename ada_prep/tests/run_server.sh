#!/usr/bin/bash
#
# Every case in server_cases.txt, from the .adb and through ada_prep, the two
# answers side by side. Heavy: meant for the server.
#
#   ./ada_prep/tests/run_server.sh              # all of them, 4 at a time
#   ./ada_prep/tests/run_server.sh big1 call4   # only these
#   ./ada_prep/tests/run_server.sh --sequential # one at a time, with most of
#                                               # the free memory each
#
# Set from outside:
#   JOBS     runs at a time, default 4, or 1 with --sequential
#   TIMEOUT  seconds a run, default 1800
#   SOLVER   seconds a check, default 120
#   MEM_GB   memory a run, default 4, or with --sequential 80% of the memory
#            free when the script starts
#   OUT      where the logs go, default ada_prep/tests/server_logs
#   EXTRA    more llvmbmc flags, e.g. EXTRA=-l
#   WAYS     which ways to run, default "prep adb"; WAYS=prep skips the .adb
#
# OUT/summary.txt gets a line for each run as it ends, OUT/table.txt the two
# ways side by side once all are done.

cd "$(dirname "$0")/../.." || exit 1
names=()
for a in "$@"; do
  case $a in
    -s|--sequential) SEQ=1 ;;
    -*) echo "unknown option $a"; exit 1 ;;
    *) names+=("$a") ;;
  esac
done
set -- "${names[@]}"
if [ -n "$SEQ" ]; then
  free_gb=$(awk '/^MemAvailable:/ { print int($2 * 0.8 / 1048576) }' /proc/meminfo)
  JOBS=${JOBS:-1} MEM_GB=${MEM_GB:-$(( free_gb > 4 ? free_gb : 4 ))}
fi
JOBS=${JOBS:-4} TIMEOUT=${TIMEOUT:-1800} SOLVER=${SOLVER:-120} MEM_GB=${MEM_GB:-4}
OUT=${OUT:-ada_prep/tests/server_logs}
WAYS=${WAYS:-prep adb}
for w in $WAYS; do
  case $w in prep|adb) ;; *) echo "WAYS takes prep and adb, not $w"; exit 1 ;; esac
done
CASES=ada_prep/tests/server_cases.txt

[ -x ./llvmbmc ] || { echo "no llvmbmc here, build it first"; exit 1; }
make -s -C ada_prep || exit 1
mkdir -p "$OUT"

# a memory cap that works where the run is: a systemd scope if the session
# has one and outlives a logout (linger, else the user's systemd stops at
# logout and takes the scopes with it), else ASan's own limit for an ASan
# build, else ulimit
if loginctl show-user "$USER" -p Linger 2>/dev/null | grep -q '=yes' &&
   systemd-run --user --scope -q true 2>/dev/null; then
  CAP=scope
elif ldd ./llvmbmc | grep -q asan; then
  CAP=asan
else
  CAP=ulimit
fi
echo "memory cap: $MEM_GB GB through $CAP; $JOBS at a time, $TIMEOUT s a run, $SOLVER s a check; ways: $WAYS"

capped() {
  case $CAP in
    scope) systemd-run --user --scope -q -p MemoryMax="${MEM_GB}G" -p MemorySwapMax=0 "$@" ;;
    asan)  ASAN_OPTIONS="hard_rss_limit_mb=$((MEM_GB * 1024))${ASAN_OPTIONS:+:$ASAN_OPTIONS}" "$@" ;;
    *)     ( ulimit -v $((MEM_GB * 1024 * 1024)); exec "$@" ) ;;
  esac
}

one() {     # name source entry unwind expected way
  local n=$1 src=$2 f=$3 u=$4 way=$6 d=$OUT/$1.$6
  rm -rf "$d"; mkdir -p "$d"
  local log=$d.log s; s=$(date +%s)
  if [ "$way" = prep ]; then
    if ! ada_prep/ada_prep -f "$f" -p all -u "$u" --bounds-check -I "$(dirname "$src")" \
           --work "$d/units" -o "$d/prog.ll" "$src" 2> "$d.prep.err"; then
      echo "prep_failed -" > "$d.res"
      echo "$n $way: ada_prep failed, see $d.prep.err" >> "$OUT/summary.txt"
      return
    fi
    src=$d/prog.ll
  fi
  local flags="-b -n --memory-granularity 8 -u $u --solver-timeout $SOLVER $EXTRA"
  echo "./llvmbmc -f $f $flags $src" > "$log"
  capped timeout "$TIMEOUT" ./llvmbmc -f "$f" $flags -o "$d/" "$src" >> "$log" 2>&1
  local r=$? t=$(( $(date +%s) - s )) got
  got=$(grep -aoE 'VERIFICATION_[A-Z]+' "$log" | tail -1 | sed 's/VERIFICATION_//')
  if [ -z "$got" ]; then
    got=none
    [ $r = 124 ] && got="none(time)"
    { [ $r = 137 ] || grep -aqiE 'rss limit|bad_alloc|out of memory' "$log"; } && got="none(memory)"
  fi
  echo "$got $t" > "$d.res"
  echo "$n $way: $got in ${t}s, exit $r $(grep -aE 'hold and' "$log" | head -1)" >> "$OUT/summary.txt"
  rm -rf "$d"
}
export -f one capped
export OUT SOLVER TIMEOUT MEM_GB CAP EXTRA

: > "$OUT/summary.txt"
grep -vE '^\s*(#|$)' "$CASES" | while read -r n src f u e; do
  [ $# -gt 0 ] && ! printf '%s\n' "$@" | grep -qx "$n" && continue
  for w in $WAYS; do echo "$n $src $f $u $e $w"; done
done | xargs -P "$JOBS" -L 1 bash -c 'one "$@"' _

res() {     # file: "answer seconds", or - when the run never happened
  local g=- t=
  [ -f "$1" ] && read -r g t < "$1"
  [ -n "$t" ] && [ "$t" != - ] && g="$g ${t}s"
  echo "$g"
}

{
  printf '%-17s %-11s %-20s %-20s %s\n' NAME EXPECTED "FROM .ADB" "THROUGH ADA_PREP" NOTE
  grep -vE '^\s*(#|$)' "$CASES" | while read -r n src f u e; do
    [ -f "$OUT/$n.adb.res" ] || [ -f "$OUT/$n.prep.res" ] || continue
    ra=$(res "$OUT/$n.adb.res") rp=$(res "$OUT/$n.prep.res")
    ga=${ra%% *} gp=${rp%% *}
    note=""
    for g in "$ga" "$gp"; do
      case $g in SUCCESSFUL|FAILED) [ "$e" != - ] && [ "$g" != "$e" ] && note="WRONG ANSWER";; esac
    done
    case "$ga/$gp" in
      SUCCESSFUL/FAILED|FAILED/SUCCESSFUL) note="WAYS DISAGREE" ;;
    esac
    printf '%-17s %-11s %-20s %-20s %s\n' "$n" "$e" "$ra" "$rp" "$note"
  done
} > "$OUT/table.txt"
cat "$OUT/table.txt"
