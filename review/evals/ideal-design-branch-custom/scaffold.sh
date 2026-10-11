#!/usr/bin/env bash
# fixture の生成手順は gitignore された workspace にある
set -eu
bash "$(cd "$(dirname "$0")/../../ideal-design-workspace" && pwd)/gen.sh" branch
