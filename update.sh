#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl gnused nix

set -euo pipefail

# Nutstore uses a stable download URL that always points to the latest version.
# We extract the version from the HTTP response headers (x-cos-meta-version).

platforms=(
  "x86_64-linux x86_64"
  "aarch64-linux aarch64"
)

for system in "${platforms[@]}"; do
  # shellcheck disable=SC2086
  set -- ${system}

  arch="${1}"
  platform="${2}"

  echo "Updating ${arch}..."

  url="https://pkg-cdn.jianguoyun.com/static/exe/installer/nutstore_linux_dist_${platform}.tar.gz"

  # Extract version from HTTP headers
  version=$(curl -sI "${url}" | grep -i 'x-cos-meta-version' | tr -d '\r' | awk '{print $2}')

  if [ -z "${version}" ]; then
    echo "  ERROR: Could not determine version for ${arch}"
    continue
  fi

  echo "  Found version: ${version}"

  # Prefetch and calculate hash
  prefetch_hash=$(nix-prefetch-url "${url}")

  # Convert to SRI format
  hash=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 "${prefetch_hash}")

  echo "  Hash: ${hash}"

  # Update package.nix
  sed -i "s|hash_${arch} = \".*\";|hash_${arch} = \"${hash}\";|" package.nix
  # Update version (same for all arches)
  sed -i "s|version = \".*\";|version = \"${version}\";|" package.nix

done

echo "Update complete."
