#!/bin/bash
set -euo pipefail
cd -P -- "$(dirname -- "$0")"
files=()
cleanup() { for file in "${files[@]}"; do rm -f -- "$file"; done; }
trap cleanup EXIT
expected='better-buzz-coffee-shop-4b8883775610'
url="https://backoffmydataca.com/?referral=$expected"
check() {
  local result file
  result=$(./poster.sh "$@")
  file=$(printf '%s\n' "$result" | sed -n 's/^Poster    //p')
  [[ -n $file && -f $file ]] || { echo 'Missing output' >&2; exit 1; }
  files+=("$file")
  [[ $result == *"Referral  $expected"* && $result == *"Verified  $url"* ]] || {
    echo "Unexpected referral or decoded URL: $result" >&2; exit 1;
  }
}
# Generation independently verifies full-image QR decoding, quiet zone, and unchanged pixels.
check '  Better   Buzz coffee shop  '
check 'Better Buzz coffee shop' 'No art.png'
check 'Better Buzz coffee shop' 'Privacy poster redesign final.png'
expected='library-b718f1354f72'
url="https://backoffmydataca.com/?referral=$expected"
check 'Library' 'Privacy poster interception.png'
[[ ${files[0]} != "${files[1]}" && ${files[1]} != "${files[2]}" && ${files[2]} != "${files[3]}" ]]
if ./poster.sh '  ' >/dev/null 2>&1 || ./poster.sh name /no/such/unsupported.png >/dev/null 2>&1 || ./poster.sh >/dev/null 2>&1; then
  echo 'Invalid input unexpectedly accepted' >&2
  exit 1
fi
printf 'Poster integration tests passed (four templates, referral, URL, placement, invalid input).\n'
