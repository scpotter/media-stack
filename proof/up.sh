#!/bin/bash
set -euo pipefail

# Starts one proof tunnel: ./up.sh private|public|limited
# Reads this tunnel's non-secret settings from the stack's ./host_config.env
# (<NAME>_WIREGUARD_ADDRESSES, <NAME>_ENDPOINT_IP, <NAME>_WIREGUARD_PUBLIC_KEY
# and <NAME>_WIREGUARD_KEY, an alias whose value is the Infisical key name of the
# tunnel's private key), logs
# in to Infisical as launch.sh does, and fetches the private key from
# /protonvpn/media-<name>/. The key is held in the environment of the compose
# command only and is never printed or written to disk.

NAME="${1:?Usage: up.sh private|public|limited}"
case "${NAME}" in
  private|public|limited) ;;
  *) echo "up.sh: unknown tunnel '${NAME}' (private, public or limited)" >&2; exit 2 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

set -a
source "${STACK_DIR}/host_config.env"
set +a
source "${HOME}/.secrets/infisical.env"

UPPER="${NAME^^}"
ADDR_VAR="${UPPER}_WIREGUARD_ADDRESSES"
ENDPOINT_VAR="${UPPER}_ENDPOINT_IP"
PUBKEY_VAR="${UPPER}_WIREGUARD_PUBLIC_KEY"
KEY_ALIAS_VAR="${UPPER}_WIREGUARD_KEY"
: "${!ADDR_VAR:?${ADDR_VAR} is not set in host_config.env: run stack-launch.sh media-stack --render-only}"
: "${!ENDPOINT_VAR:?${ENDPOINT_VAR} is not set in host_config.env}"
: "${!PUBKEY_VAR:?${PUBKEY_VAR} is not set in host_config.env}"
: "${!KEY_ALIAS_VAR:?${KEY_ALIAS_VAR} is not set in host_config.env}"

export INFISICAL_TOKEN
INFISICAL_TOKEN=$(infisical login \
  --method=universal-auth \
  --client-id="${LAUNCHMEDIA_STACK_CLIENT_ID}" \
  --client-secret="${LAUNCHMEDIA_STACK_CLIENT_SECRET}" \
  --domain="${INFISICAL_API_URL}" \
  --silent --plain)

# Captured into a variable, not eval'd from the substitution, so a failed
# export trips `set -e` instead of starting a tunnel with an empty key.
TUNNEL_SECRETS=$(infisical export \
  --domain="${INFISICAL_API_URL}" \
  --projectId="${CONNECTIVITY_PROJECT_ID}" \
  --env=prod \
  --path="/protonvpn/media-${NAME}/" \
  --format=dotenv-export)
eval "${TUNNEL_SECRETS}"

KEY_NAME="${!KEY_ALIAS_VAR}"
: "${!KEY_NAME:?the Infisical folder /protonvpn/media-${NAME}/ returned no ${KEY_NAME}}"

export WIREGUARD_PRIVATE_KEY="${!KEY_NAME}"
export WIREGUARD_ADDRESSES="${!ADDR_VAR}"
case "${NAME}" in
  private) export IPV6_SUBNET="fd00:11a:1::/64" ;;
  public)  export IPV6_SUBNET="fd00:11a:2::/64" ;;
  limited) export IPV6_SUBNET="fd00:11a:3::/64" ;;
esac
export VPN_ENDPOINT_IP="${!ENDPOINT_VAR}"
export WIREGUARD_PUBLIC_KEY="${!PUBKEY_VAR}"

exec docker compose -p "proof-${NAME}" -f "${SCRIPT_DIR}/proof.compose.yaml" up -d
