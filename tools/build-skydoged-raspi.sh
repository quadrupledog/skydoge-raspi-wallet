#!/bin/sh
# Build official Skydoge v0.45.3b for Raspberry Pi OS.
# Does not read, replace, or print a wallet.
set -eu

TAG=v0.45.3b
SRC=${SKYDOGE_SRC:-"$HOME/skydoge-src/mainchain"}
PREFIX=${PREFIX:-"$HOME/.local"}
JOBS=${JOBS:-1}

echo "This build uses one compiler job by default. On a 4 GB Pi, stop skydoged first."
if pgrep -x skydoged >/dev/null 2>&1; then
  echo "skydoged is running. Stop it before building, or the Pi may run out of memory." >&2
  exit 1
fi

mkdir -p "$(dirname "$SRC")"
if [ ! -d "$SRC/.git" ]; then
  git clone --branch "$TAG" --depth 1 https://github.com/skydogenet/mainchain.git "$SRC"
fi
cd "$SRC"
git fetch --depth 1 origin tag "$TAG"
git checkout "$TAG"

python3 - << 'PY'
from pathlib import Path
p = Path("src/net.cpp")
text = p.read_text()
old = "UPNP_GetValidIGD(devlist, &urls, &data, lanaddr, sizeof(lanaddr));"
new = "UPNP_GetValidIGD(devlist, &urls, &data, lanaddr, sizeof(lanaddr), NULL, 0);"
if old in text:
    p.write_text(text.replace(old, new, 1))
    print("Applied miniupnpc compatibility fix.")
elif new in text:
    print("miniupnpc fix already present.")
else:
    raise SystemExit("Could not find the UPnP call in src/net.cpp. Refusing to build an unknown tree.")
PY

./autogen.sh
./configure --disable-tests --disable-bench --with-incompatible-bdb --with-gui=no --with-miniupnpc
make -j"$JOBS"
mkdir -p "$PREFIX/bin"
install -m 755 src/skydoged src/skydoge-cli "$PREFIX/bin/"
echo "Installed skydoged and skydoge-cli to $PREFIX/bin"
echo "Add it to PATH if needed: export PATH=\"$PREFIX/bin:\$PATH\""
