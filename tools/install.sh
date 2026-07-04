#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
codex_home="${CODEX_HOME:-$HOME/.codex}"
skill_name="imagegen-custom-env"
source_dir="$repo_root/skills/$skill_name"
target_dir="$codex_home/skills/$skill_name"

if [[ ! -f "$source_dir/SKILL.md" ]]; then
  echo "Missing skill source: $source_dir/SKILL.md" >&2
  exit 2
fi

mkdir -p "$target_dir"
rsync -a --delete \
  --exclude '__pycache__/' \
  --exclude '*.pyc' \
  "$source_dir/" "$target_dir/"

echo "Installed $skill_name to $target_dir"
