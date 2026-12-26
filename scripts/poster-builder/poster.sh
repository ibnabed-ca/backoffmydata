#!/bin/bash
set -eu

if [[ ( $# != 1 && $# != 2 ) || ! ${1:-} =~ [^[:space:]] ]]; then
  echo 'Usage: ./poster.sh "Better Buzz coffee shop" [template.png]' >&2
  exit 2
fi

# Resolve an optional relative template path before switching to the script directory.
if [[ $# == 2 && $2 != /* ]]; then
  set -- "$1" "$PWD/$2"
fi
cd -P -- "$(dirname -- "$0")"
exec /usr/bin/swift Poster.swift "$@"
