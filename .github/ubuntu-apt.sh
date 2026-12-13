#!/usr/bin/env bash
set -euo pipefail

# These disposable Ubuntu 24.04 runners only need the signed distribution
# archives. Playwright also invokes apt-get under sudo during --with-deps.
test -s /etc/apt/sources.list.d/ubuntu.sources
sudo tee /etc/apt/apt.conf.d/99-ci-ubuntu-only >/dev/null <<'APT'
Dir::Etc::sourcelist "/etc/apt/sources.list.d/ubuntu.sources";
Dir::Etc::sourceparts "-";
Acquire::Retries "3";
APT
