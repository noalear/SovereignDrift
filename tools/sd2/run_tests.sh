#!/bin/sh
# Runs every tools/sd2/*_test.gd headless.  Usage: tools/sd2/run_tests.sh [godot-binary]
GODOT="${1:-godot}"
cd "$(dirname "$0")/../.." || exit 2
fail=0
for f in tools/sd2/*_test.gd; do
	name=$(basename "$f" _test.gd)
	echo "== $name"
	out=$("$GODOT" --headless --path . -- --sd2-test="$name" 2>&1)
	code=$?
	echo "$out" | grep -E "^\s+(ok|FAIL)|checks,|SCRIPT ERROR|ERROR:|Parse Error" | grep -v "^\s+ok" 
	if [ $code -ne 0 ] || echo "$out" | grep -q "SCRIPT ERROR\|Parse Error"; then
		echo "   FAILED ($name, exit $code)"
		fail=1
	fi
done
[ $fail -eq 0 ] && echo "ALL SD2 TESTS PASSED"
exit $fail
