#!/bin/bash
################################################################################
# WARNING: managed by ansible @ https://github.com/guhcampos/dotfiles
# Manual edits may be overwritten.
# -----------------------------------------------------------------------------
# ACP client wrapper: starts OpenCode's stdio Agent Client Protocol adapter as
# the selected sandbox user. ACP uses a private server for this process rather
# than the launchd-managed shared HTTP server.
#
# usage: opencode-acp-client <profile-or-account>
################################################################################

set -u

selector="${1:?usage: opencode-acp-client <profile-or-account>}"
account=""

case "${selector}" in
{% for u in sandbox_users %}
    "{{ u.profile }}"|"{{ u.account }}") account="{{ u.account }}" ;;
{% endfor %}
    *) echo "workstation: unknown sandbox or account ${selector}" >&2; exit 1 ;;
esac

home="/Users/${account}"
if [ ! -d "${home}" ]; then
    echo "workstation: sandbox home ${home} does not exist" >&2
    exit 1
fi

cd "${home}" || exit 1


exec /usr/bin/sudo -n -u "${account}" -H \
    /bin/bash -c 'set -a; [ -f "${HOME}/.env" ] && . "${HOME}/.env"; set +a; exec /usr/bin/env PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" /opt/homebrew/bin/opencode acp'
