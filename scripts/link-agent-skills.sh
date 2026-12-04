#!/bin/bash
################################################################################
# Link my `guhcampos-skills` to a flat `$HOME/.agents/skills` directory.
#
# This is needed because some harnesses don't recursively scan skill directories
# for skills, notably Claude Code and Zed. My repository is organized in
# categories, and I'd like to keep it like that.
# ------------------------------------------------------------------------------
# Required Global Variables
# -----------------------------------------------------------------------------
# AGENT_SKILLS_REPO_URL: URL to clone my `guhcampos-skills` repo from.
# AGENT_SKILLS_REPO_DIR: Where to clone the repository to.
# AGENT_SKILLS_DIR: The shared skills directory to build the structure on.
################################################################################

set -euo pipefail

################################################################################
# Clone or update the agent skills repository.
################################################################################
_clone_repository() {
  local _url="$1"
  local _directory="$2"

  mkdir -p "$(dirname "$_directory")"

  # Pull an existing checkout; otherwise clone the repository into place.
  if [[ -d "$_directory" ]]; then
    git -C "$_directory" pull --ff-only
  else
    git clone "$_url" "$_directory"
  fi
}

################################################################################
# Remove broken symlinks `${AGENT_SKILLS_DIR}`.
################################################################################
_unlink_broken_skills() {
  local _link

  # Check every entry, removing only symlinks whose targets no longer exist.
  for _link in "$AGENT_SKILLS_DIR"/*; do
    [[ -L "$_link" && ! -e "$_link" ]] || continue
    printf 'link-agent-skills: removing broken link %s\n' "$_link"
    rm "$_link"
  done
}

################################################################################
# Load optional per-machine disabled lists from the workstation YAML config.
################################################################################
_load_disabled_skills() {
  local _config_file _disabled_categories_output _disabled_skills_output
  local _category _skill_name

  _disabled_categories=("")
  _disabled_skills=("")
  _config_file="${XDG_CONFIG_HOME:-${HOME}/.config}/guhcampos/config.yaml"
  [[ -f "$_config_file" ]] || return 0

  _disabled_categories_output="$(yq -r '(.skills."disabled-categories" // []) | .[]' "$_config_file")"
  _disabled_skills_output="$(yq -r '(.skills."disabled-skills" // []) | .[]' "$_config_file")"

  while IFS= read -r _category; do
    if [[ -n "$_category" ]]; then
      _disabled_categories+=("$_category")
    fi
  done <<<"$_disabled_categories_output"

  while IFS= read -r _skill_name; do
    if [[ -n "$_skill_name" ]]; then
      _disabled_skills+=("$_skill_name")
    fi
  done <<<"$_disabled_skills_output"
}

################################################################################
# Return success when a category or skill name appears in the disabled lists.
################################################################################
_is_skill_disabled() {
  local _category="$1" _skill_name="$2" _disabled

  for _disabled in "${_disabled_categories[@]}"; do
    if [[ "$_category" == "$_disabled" ]]; then
      return 0
    fi
  done

  for _disabled in "${_disabled_skills[@]}"; do
    if [[ "$_skill_name" == "$_disabled" ]]; then
      return 0
    fi
  done

  return 1
}

################################################################################
# Remove links for disabled skills, without touching links from other sources.
################################################################################
_unlink_disabled_skills() {
  local _link _source _category _skill_name

  for _link in "$AGENT_SKILLS_DIR"/*; do
    [[ -L "$_link" ]] || continue
    _source="$(readlink "$_link")"
    case "$_source" in
    "$AGENT_SKILLS_REPO_DIR"/skills/*/*) ;;
    *) continue ;;
    esac

    _category="${_source%/*}"
    _category="${_category##*/}"
    _skill_name="${_source##*/}"
    if _is_skill_disabled "$_category" "$_skill_name"; then
      printf 'link-agent-skills: removing disabled skill %s (category %s)\n' \
        "$_skill_name" "$_category"
      rm "$_link"
    fi
  done
}

################################################################################
# Keep an exact existing link and log conflicts without aborting the sync.
################################################################################
_replace_linked_skill() {
  local _name="$1"
  local _skill_dir="$2"
  local _dest="$AGENT_SKILLS_DIR/$1"
  local _current_source

  if ! _current_source="$(readlink "$_dest")"; then
    printf 'link-agent-skills: failed to read existing symlink %s\n' "$_dest" >&2
    return 0
  fi

  if [[ "$_current_source" == "$_skill_dir" ]]; then
    printf 'link-agent-skills: already linked %s\n' "$_name"
  else
    printf 'link-agent-skills: refusing to replace existing symlink %s -> %s\n' \
      "$_dest" "$_current_source" >&2
    return 0
  fi
}

################################################################################
# Create a skill link and log failures without aborting the remaining links.
################################################################################
_link_new_skill() {
  local _skill_name="$1"
  local _skill_dir="$2"
  local _dest="$AGENT_SKILLS_DIR/$1"

  if [[ -e "$_dest" || -L "$_dest" ]]; then
    printf 'link-agent-skills: refusing to replace existing path %s\n' "$_dest" >&2
    return 0
  fi

  printf 'link-agent-skills: linking %s -> %s\n' "$_skill_name" "$_skill_dir"
  if ! ln -s "$_skill_dir" "$_dest"; then
    printf 'link-agent-skills: failed to create link %s -> %s\n' \
      "$_dest" "$_skill_dir" >&2
    return 0
  fi
}

################################################################################
# Link skills/<category>/<skill-name> directories into AGENT_SKILLS_DIR.
# Require SKILL.md and route existing versus new destinations to their handlers.
################################################################################
_link_skills() {
  local _skill_dir _skill_name _skill_category

  for _skill_dir in "$AGENT_SKILLS_REPO_DIR"/skills/*/*; do
    [[ -d "$_skill_dir" ]] || continue          # ignore non-directories
    [[ -f "$_skill_dir/SKILL.md" ]] || continue # ignore non-skill directories

    _skill_name="${_skill_dir##*/}"
    _skill_category="${_skill_dir%/*}"
    _skill_category="${_skill_category##*/}"
    if _is_skill_disabled "$_skill_category" "$_skill_name"; then
      printf 'link-agent-skills: skipping disabled skill %s (category %s)\n' \
        "$_skill_name" "$_skill_category"
      continue
    fi

    if [[ -L "$AGENT_SKILLS_DIR/$_skill_name" ]]; then
      _replace_linked_skill "$_skill_name" "$_skill_dir"
    else
      _link_new_skill "$_skill_name" "$_skill_dir"
    fi
  done
}

################################################################################
# MAIN SCRIPT
# -----------------------------------------------------------------------------
# The core execution is simple: we create the shared skills directory, usually
# `$HOME/.agents/skills`, clone my skills repository to `.local/share` and
# individually symlink skills to a flat structure, so it's compatible with any
# harness, including the ones that don't recursively scan skill directories like
# `claude` and `zed`.
################################################################################

mkdir -p "${AGENT_SKILLS_DIR}"

_clone_repository "${AGENT_SKILLS_REPO_URL}" "${AGENT_SKILLS_REPO_DIR}"

_load_disabled_skills
_unlink_broken_skills
_unlink_disabled_skills
_link_skills
