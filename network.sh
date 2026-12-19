#!/bin/bash
set -euo pipefail

# media-stack has zero external repo dependencies, so it's the producer of
# this shared network per the docker-network-ownership principle — a
# dependent repo (e.g. the planned, separate tracker-ratios repo) joins
# this network as external and documents the dependency in its own README;
# it never recreates it.
# media-net has IPv6 on, with a fixed private subnet, because Gluetun puts a
# tunnel's IPv6 address on tun0 only when its Docker network has IPv6. Docker
# picks the IPv4 subnet. An existing media-net is never recreated here (that
# would drop every container on it): if it has no IPv6, this warns and goes on.
if docker network inspect media-net >/dev/null 2>&1; then
  if [[ "$(docker network inspect -f '{{.EnableIPv6}}' media-net)" != "true" ]]; then
    echo "network.sh: WARNING: media-net exists without IPv6; the tunnels will have no IPv6 until it is recreated (stop the stack, docker network rm media-net, launch again)" >&2
  fi
else
  docker network create --ipv6 --subnet fd00:d0c:11a::/64 media-net
fi
