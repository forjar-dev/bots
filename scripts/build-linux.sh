#!/bin/sh
# Kept for existing callers: x86_64 unless --target says otherwise. See package-linux.sh.
exec "$(dirname "$0")/package-linux.sh" --target x86_64 "$@"
