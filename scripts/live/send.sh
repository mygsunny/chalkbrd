#!/bin/zsh
# send.sh dir "cmd"
D=$1; rm -f $D/done; printf '%s\n' "$2" > $D/in.tmp; mv $D/in.tmp $D/in
for i in {1..4000}; do [ -f $D/done ] && exit 0; sleep 0.1; done; echo timeout; exit 1
