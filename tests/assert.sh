#!/bin/bash
FAIL=0
assert_eq() {
  if [ "$1" != "$2" ]; then echo "FAIL: [$1] != [$2] (in $3)"; FAIL=1; else echo "PASS: $3"; fi
}
summary() {
  if [ "$FAIL" = 1 ]; then echo "TESTS FAILED"; exit 1; else echo "ALL TESTS PASSED"; fi
}
