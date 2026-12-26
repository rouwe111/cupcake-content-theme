#!/usr/bin/env bash
# Execute the checked-in remote script over a pinned SSH connection.
set -euo pipefail
mode="${1:?check or deploy}"
version="${2:-}"
digest="${3:-}"
[[ "$mode" == check || "$mode" == deploy ]]
[[ "${WP_SSH_HOST:-}" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]+$ ]]
[[ "${WP_SSH_USER:-}" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]+$ ]]
[[ "${WP_PATH:-}" =~ ^/[a-zA-Z0-9._/-]*$ ]]
[[ "${WP_SITE_URL:-}" =~ ^https://[a-zA-Z0-9][a-zA-Z0-9.-]+(/[a-zA-Z0-9._/-]*)?$ ]]
[[ -n "${WP_SSH_KNOWN_HOSTS:-}" ]]
if [[ "$mode" == deploy ]]; then
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
    [[ "$digest" =~ ^[a-f0-9]{64}$ ]]
fi
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
umask 077
printf '%s\n' "$WP_SSH_KNOWN_HOSTS" > "$work/known_hosts"
options=(-F /dev/null -T -p 22 -o StrictHostKeyChecking=yes
    -o "UserKnownHostsFile=$work/known_hosts" -o GlobalKnownHostsFile=/dev/null
    -o ConnectTimeout=20 -o NumberOfPasswordPrompts=1 -o IdentitiesOnly=yes)
if [[ -n "${WP_SSH_PRIVATE_KEY:-}" && -z "${WP_SSH_PASSWORD:-}" ]]; then
    printf '%s\n' "$WP_SSH_PRIVATE_KEY" > "$work/key"
    options+=(-i "$work/key" -o BatchMode=yes -o PreferredAuthentications=publickey)
elif [[ -n "${WP_SSH_PASSWORD:-}" && -z "${WP_SSH_PRIVATE_KEY:-}" ]]; then
    # STRATO documents password auth. OpenSSH askpass avoids passwords in arguments.
    printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$WP_SSH_PASSWORD"' > "$work/askpass"
    chmod 700 "$work/askpass"
    export SSH_ASKPASS="$work/askpass" SSH_ASKPASS_REQUIRE=force DISPLAY=:0
    options+=(-o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive)
else
    echo "::error::Configure exactly one SSH authentication method."
    exit 1
fi

# All interpolated arguments have been validated above; no credentials reach the server script.
ssh "${options[@]}" "$WP_SSH_USER@$WP_SSH_HOST" \
    "sh -s -- '$mode' '$WP_PATH' '$WP_SITE_URL' '$version' '$digest'" \
    < scripts/strato-remote.sh
