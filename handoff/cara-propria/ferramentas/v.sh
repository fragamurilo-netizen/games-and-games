#!/usr/bin/env bash
# v.sh NOME "ordem1" "ordem2"...: manda e espera
n="$1"; shift; rm -f /tmp/cp/vivo/$n.ok; printf '%s\n' "$@" > /tmp/cp/vivo/$n.tmp; mv /tmp/cp/vivo/$n.tmp /tmp/cp/vivo/$n.cmd
for i in $(seq 1 1100); do [ -f /tmp/cp/vivo/$n.ok ] && break; sleep .1; done
tail -1 /tmp/cp/vivo/$n.txt; grep -E "SHADER ERROR|SCRIPT ERROR|^ERROR" /tmp/cp/vivo/$n.txt | sort | uniq -c | head -5
