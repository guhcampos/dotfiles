#!/bin/bash
################################################################################
# WARNING: managed by ansible @ https://github.com/guhcampos/dotfiles
# Manual edits may be overwritten.
# -----------------------------------------------------------------------------
# opencode client wrapper: connects your local opencode TUI to a sandbox
# user's on-demand agent server, supplying the fixed agent password from the
# sandbox home. Running this as the primary user also wakes the server up:
# the launchd listener spawns it on the first connection.
#
# usage: opencode-client <profile-or-account>
################################################################################

set -u

selector="${1:?usage: opencode-client <profile-or-account>}"
account=""
group=""
port=""

case "${selector}" in
{% for u in sandbox_users %}
    "{{ u.profile }}"|"{{ u.account }}") account="{{ u.account }}"; group="{{ u.group }}"; port={{ u.public_port }} ;;
{% endfor %}
    *) echo "workstation: unknown sandbox or account ${selector}" >&2; exit 1 ;;
esac

password_file="/Users/${account}/.config/opencode/agent-password"
if [ ! -r "${password_file}" ]; then
    echo "workstation: cannot read ${password_file} (are you in the group ${group}?)" >&2
    exit 1
fi

OPENCODE_PASSWORD="$(cat "${password_file}")"
export OPENCODE_PASSWORD
exec /opt/homebrew/bin/opencode --server "http://127.0.0.1:${port}"
