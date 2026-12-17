#!/bin/bash
####################################################################################################
# guhcampos: run-test
# -------------------------------------------------------------------------------------------------
# Run our `make` targets inside a Linux container to validate they work properly.
####################################################################################################

set -euo pipefail

docker run --rm \
  --volume "${PWD}:/repo:ro" \
  --workdir /repo \
  "${GUHCAMPOS_TEST_DEBIAN_IMAGE}" \
  bash -c '
    set -e
    apt-get update -qq && apt-get install -y -qq --no-install-recommends make git yq ca-certificates > /dev/null
    for target in basic full full-ai; do
      echo
      echo "==> make ${target}"
      make "${target}"
    done
  '
