# Every program of test/programs runs on every board, and must print what its
# last comment lines say (`# => line`); `# only:` names the boards it is for.
# One that never ends (`# endless: 3`) is stopped after that many seconds, and its
# first lines count. Every program of test/refused must be refused with the words
# after `# refused:`. Read by ../mcu.
passed=0 failed=0
result() {
  if [ "$1" = 0 ]; then passed=$((passed + 1)); printf '  ok      %s\n' "$2"
  else failed=$((failed + 1)); printf '  FAILED  %s\n' "$2"; [ -z "${3:-}" ] || sed 's/^/          /' "$3"; fi
}
mkdir -p "$work"
MCU_LINE=""
for b in $(boards); do
  # A board with no emulator is built for, and that is all that can be said here.
  emulator=""; . "$root/boards/$b/board.conf"; runs=$emulator
  for p in "$root"/test/programs/*.iyi "$root"/examples/*.iyi; do
    name="$b: $(basename "$p" .iyi)"
    only=$(sed -n 's/^# only: //p' "$p")
    case " ${only:-$b} " in *" $b "*) ;; *) continue ;; esac
    ends=$(sed -n 's/^# ends: //p' "$p")
    sed -n 's/^# => \{0,1\}//p' "$p" >"$work/wanted"
    if ! build "$p" "$b" >"$work/said" 2>&1; then result 1 "$name (was not built)" "$work/said"; continue; fi
    [ -n "$runs" ] || { result 0 "$name (built, not run)"; continue; }
    endless=$(sed -n 's/^# endless: //p' "$p")
    code=0; MCU_SECONDS=${endless:-10}; emulate >"$work/got" || code=$?
    if [ -n "$endless" ]; then
      ends=143
      head -n "$(wc -l <"$work/wanted")" "$work/got" >"$work/first"; mv "$work/first" "$work/got"
    fi
    diff "$work/wanted" "$work/got" >"$work/diff" && [ $code = "${ends:-0}" ] && ok=0 || ok=1
    [ $ok = 0 ] || printf 'exit code %s, wanted %s\n' $code "${ends:-0}" >>"$work/diff"
    result $ok "$name" "$work/diff"
  done
done
# The serial line given to another program (MCU_LINE): this one asks the device of
# test/interop for a number, in Modbus, and the line's name goes when it ends.
line_is_open() {
  rm -f "$work/line"
  ( MCU_LINE=$work/line MCU_SECONDS=20; emulate ) >"$work/got" 2>&1 &
  board_runs=$!
  tries=0
  until [ -s "$work/line" ]; do tries=$((tries + 1)); [ $tries -lt 100 ] || break; sleep 0.1; done
  : >"$work/answer"
  if [ -s "$work/line" ]; then
    exec 3<>"$(cat "$work/line")"
    stty raw -echo <&3
    dd bs=1 count=7 <&3 >"$work/answer" 2>/dev/null &
    reads=$!
    # Device 7, one input register from address 0. Until it answers: QEMU looks
    # only once a second whether somebody has opened the line.
    tries=0
    while [ $tries -lt 10 ] && kill -0 $reads 2>/dev/null; do
      printf '\007\004\000\000\000\001\061\254' >&3
      tries=$((tries + 1)); sleep 0.5
    done
    kill $reads 2>/dev/null || true; wait $reads 2>/dev/null || true
    exec 3>&-
  fi
  kill $board_runs 2>/dev/null || true; wait $board_runs 2>/dev/null || true
  od -An -tx1 "$work/answer" | tr -d ' \n' >>"$work/got"
  # 235, and nothing of it on the screen.
  [ "$(cat "$work/got")" = "$1" ] && [ ! -e "$work/line" ]
}
b=$default_board; . "$root/boards/$b/board.conf"
if build "$root/test/interop/device.iyi" "$b" >"$work/said" 2>&1; then
  line_is_open 07040200eb717f && ok=0 || ok=1
  result $ok "$b: its line, given to another program" "$work/got"
else result 1 "$b: its line, given to another program (was not built)" "$work/said"; fi
for p in "$root"/test/refused/*.iyi; do
  if build "$p" "$default_board" >"$work/said" 2>&1; then result 1 "refused: $(basename "$p" .iyi) (it was built)"; continue; fi
  grep -qF "$(sed -n 's/^# refused: //p' "$p")" "$work/said" && ok=0 || ok=1
  result $ok "refused: $(basename "$p" .iyi)" "$work/said"
done
printf '%s passed, %s failed\n' $passed $failed
[ $failed = 0 ]
