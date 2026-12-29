#!/bin/zsh
# go.sh folder [NAME=value …]: starts a silent test copy that keeps its settings and boards in `folder`, behind all other windows. CHALK_SHOW=1 brings it to the front.
D=${1:?folder}; shift; mkdir -p "$D"; rm -f "$D/in" "$D/done"; cd "${0:A:h}/../.."
A="$PWD/build/Build/Products/Debug/chalkbrd.app/Contents/MacOS/chalkbrd"
(env CHALK_DEBUG="$D" CHALK_SILENT=1 "$@" "$A" >"$D/out.log" 2>"$D/log" & echo $! >"$D/pid")
sleep 3; kill -0 $(cat "$D/pid") && echo "running $(cat "$D/pid")"
