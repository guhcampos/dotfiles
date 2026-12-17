#!/bin/bash
####################################################################################################
# guhcampos: link maintenance script
# -------------------------------------------------------------------------------------------------
# This just links the maintenance script into `$HOME/.local/bin` so it's available in our default
# `PATH`.
####################################################################################################

set -euo pipefail

echo "guhcampos: linking ${GUHCAMPOS_MAINTENANCE_BIN}"
mkdir -p "$(dirname "${GUHCAMPOS_MAINTENANCE_BIN}")"
ln -sfn "${GUHCAMPOS_MAINTENANCE_SCRIPT}" "${GUHCAMPOS_MAINTENANCE_BIN}"
