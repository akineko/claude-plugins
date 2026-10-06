#!/usr/bin/env bash
# fixture は gitignore された workspace にある（再生成は same-page-harvest-workspace/ を参照）
set -eu
src="$(cd "$(dirname "$0")/../../../same-page-harvest-workspace/fixture-empty" && pwd)"
cp -r "$src/." .
