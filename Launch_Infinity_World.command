#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [ -x ./node ]; then exec ./node launch.mjs "$@"; fi
if [ ! -d node_modules ]; then npm ci; fi
exec node launch.mjs "$@"
