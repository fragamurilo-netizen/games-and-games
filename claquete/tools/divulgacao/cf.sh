#!/bin/bash
[ -e /tmp/vv/cl/$1.ok ] && exit; LIM=2400 /tmp/vv/c.sh $1 1 cl > /tmp/vv/cl/$1.res 2>&1; grep -q "SCRIPT ERROR" /tmp/vv/cl/$1.log || touch /tmp/vv/cl/$1.ok
