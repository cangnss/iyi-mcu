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
for p in "$root"/test/refused/*.iyi; do
  if build "$p" "$default_board" >"$work/said" 2>&1; then result 1 "refused: $(basename "$p" .iyi) (it was built)"; continue; fi
  grep -qF "$(sed -n 's/^# refused: //p' "$p")" "$work/said" && ok=0 || ok=1
  result $ok "refused: $(basename "$p" .iyi)" "$work/said"
done
printf '%s passed, %s failed\n' $passed $failed
[ $failed = 0 ]
