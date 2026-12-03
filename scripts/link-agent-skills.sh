#!/bin/bash
set -euo pipefail

repo_url="${AGENT_SKILLS_REPO_URL:-https://github.com/guhcampos/guhcampos-skills.git}"
repo_dir="${AGENT_SKILLS_REPO_DIR:-${HOME}/.local/share/guhcampos-skills}"
skills_dir="${AGENT_SKILLS_DIR:-${HOME}/.agents/skills}"

if [[ -d "$repo_dir" ]] && git -C "$repo_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git -C "$repo_dir" remote set-url origin "$repo_url"
  git -C "$repo_dir" pull --ff-only
elif [[ -e "$repo_dir" ]]; then
  printf 'link-agent-skills: refusing to use non-Git path %s\n' "$repo_dir" >&2
  exit 1
else
  mkdir -p "$(dirname "$repo_dir")"
  git clone -- "$repo_url" "$repo_dir"
fi

repo_dir="$(cd "$repo_dir" && pwd -P)"
if [[ ! -d "$repo_dir/skills" ]]; then
  printf 'link-agent-skills: missing skills directory in %s\n' "$repo_dir" >&2
  exit 1
fi
mkdir -p "$skills_dir"

skill_names=("")
skill_sources=("")
invalid_skill_dirs=0
for skill_dir in "$repo_dir"/skills/*/*; do
  [[ -d "$skill_dir" ]] || continue

  if [[ ! -f "$skill_dir/SKILL.md" ]]; then
    printf 'link-agent-skills: skipping %s (expected SKILL.md)\n' "$skill_dir" >&2
    invalid_skill_dirs=$((invalid_skill_dirs + 1))
    continue
  fi

  name="${skill_dir##*/}"
  for existing_name in "${skill_names[@]}"; do
    if [[ "$existing_name" == "$name" ]]; then
      printf 'link-agent-skills: duplicate skill name %s\n' "$name" >&2
      exit 1
    fi
  done

  dest="$skills_dir/$name"
  if [[ -L "$dest" ]]; then
    current_source="$(readlink "$dest")"
    if [[ "$current_source" == "$skill_dir" ]]; then
      printf 'link-agent-skills: already linked %s\n' "$name"
    elif [[ "$current_source" == "$repo_dir"/skills/* ]]; then
      printf 'link-agent-skills: updating link %s\n' "$name"
      ln -sfn "$skill_dir" "$dest"
    else
      printf 'link-agent-skills: refusing to replace unrelated symlink %s -> %s\n' \
        "$dest" "$current_source" >&2
      exit 1
    fi
  elif [[ -e "$dest" ]]; then
    printf 'link-agent-skills: refusing to replace existing path %s\n' "$dest" >&2
    exit 1
  else
    printf 'link-agent-skills: linking %s -> %s\n' "$dest" "$skill_dir"
    ln -s "$skill_dir" "$dest"
  fi

  skill_names+=("$name")
  skill_sources+=("$skill_dir")
done

if [[ "${#skill_names[@]}" -eq 1 && "$invalid_skill_dirs" -gt 0 ]]; then
  printf 'link-agent-skills: no valid skills found under %s/skills\n' "$repo_dir" >&2
  exit 1
fi

for link in "$skills_dir"/*; do
  [[ -L "$link" ]] || continue

  current_source="$(readlink "$link")"
  case "$current_source" in
  "$repo_dir"/skills/*/*) ;;
  *) continue ;;
  esac

  keep=0
  name="${link##*/}"
  for index in "${!skill_names[@]}"; do
    [[ "$index" -eq 0 ]] && continue
    if [[ "${skill_names[$index]}" == "$name" && "${skill_sources[$index]}" == "$current_source" ]]; then
      keep=1
      break
    fi
  done

  if [[ "$keep" -eq 0 ]]; then
    printf 'link-agent-skills: removing stale link %s\n' "$link"
    rm "$link"
  fi
done
