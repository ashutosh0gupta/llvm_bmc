#!/usr/bin/bash
#
# Run the commands in commands_to_run and log each one to logs/<name>.log
#
#   ./benchmark/ada_src/run_all.sh              # everything
#   ./benchmark/ada_src/run_all.sh small        # all but the big cases
#   ./benchmark/ada_src/run_all.sh big          # only the big cases
#   ./benchmark/ada_src/run_all.sh sin1 fp2     # only these
#
# TIMEOUT is the most seconds one file may take, 3600 unless set.

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE/../.." || exit 1
TIMEOUT=${TIMEOUT:-3600}
LOGS=$HERE/logs

[ -x ./llvmbmc ] || { echo "no llvmbmc in $PWD, build it first"; exit 1; }
mkdir -p "$LOGS"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

wanted() {
  [ $# -eq 1 ] && return 0
  local n=$1 a; shift
  for a in "$@"; do
    case $a in
      small) [[ $n != big* ]] && return 0 ;;
      big)   [[ $n == big* ]] && return 0 ;;
      *)     [ "$n" = "$a" ] && return 0 ;;
    esac
  done
  return 1
}

mapfile -t cmds < <(grep -oE '\./llvmbmc .*\.adb' "$HERE/commands_to_run")
bad=0; ran=0

{
printf '%-13s %-11s %-13s %6s  %s\n' FILE EXPECTED RESULT TIME ''
for c in "${cmds[@]}"; do
  n=$(basename "$c" .adb)
  wanted "$n" "$@" || continue
  ran=$((ran+1))
  want=$(grep -m1 -oP '(?<=expected: )\w+' "$HERE/$n.adb")
  log=$LOGS/$n.log

  echo "$c" > "$log"
  t=$SECONDS
  timeout "$TIMEOUT" $c -o "$out/" >> "$log" 2>&1 < /dev/null
  rc=$?
  t=$((SECONDS-t))

  got=$(grep -oP '(?<=LLVM_BMC_VERIFICATION_)[A-Z]+' "$log" | tail -1)
  [ -n "$got" ] || { [ $rc -eq 124 ] && got=TIMEOUT || got=ERROR; }

  note=
  case $got in
    "$want")      note=ok ;;
    INCONCLUSIVE) note=$(grep -oE '[0-9]+ of [0-9]+ specifications hold' "$log" | tail -1) ;;
    TIMEOUT)      note="stopped after $TIMEOUT s" ;;
    *)            note=WRONG; bad=$((bad+1)) ;;
  esac
  printf '%-13s %-11s %-13s %5ss  %s\n' "$n" "$want" "$got" "$t" "$note"
done
echo
echo "$ran run, $bad wrong"
} > >(tee "$LOGS/summary.txt")
wait
[ $ran -gt 0 ] && [ $bad -eq 0 ]
