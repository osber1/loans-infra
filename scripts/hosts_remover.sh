#!/bin/bash

if [ $# -ne 1 ]; then
    echo "Usage: $0 <filename>"
    exit 1
fi

# Written back in place, as "sed -i" differs between Linux and macOS
remaining=$(sed '/osber\.io/d' "$1") || exit 1
printf '%s\n' "$remaining" > "$1"
