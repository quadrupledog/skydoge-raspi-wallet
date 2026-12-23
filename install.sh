#!/bin/sh
# One-click installer for the Skydoge Raspberry Pi web wallet.
# It installs the local web page and starts it. It does not download a wallet,
# print keys, or replace an existing wallet.dat.
set -eu

REPO_URL=https://github.com/quadrupledog/skydoge-raspi-wallet.git
PORT=${PORT:-3456}

if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  echo "Node.js and npm are required. On Raspberry Pi OS: sudo apt install nodejs npm" >&2
  exit 1
fi

if [ -f "$(dirname "$0")/server.js" ]; then
  DEST=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
else
  DEST=${SKYDOGE_WALLET_HOME:-"$HOME/skydoge-raspi-wallet"}
  if [ ! -f "$DEST/server.js" ]; then
    git clone --depth 1 "$REPO_URL" "$DEST"
  fi
fi

cd "$DEST"
npm install --omit=dev

mkdir -p "$HOME/.skydoge"
CONF="$HOME/.skydoge/skydoge.conf"
touch "$CONF"
chmod 600 "$CONF"
set_conf() {
  if ! grep -q "^$1=" "$CONF"; then
    echo "$1=$2" >> "$CONF"
  fi
}
set_conf server 1
set_conf rpcbind 127.0.0.1
set_conf rpcallowip 127.0.0.1
set_conf rpcport 9325
set_conf rpcworkqueue 32
set_conf rpcthreads 4
set_conf rest 1
set_conf listen 0
set_conf dbcache 256
grep -qx 'addnode=treenode.net:12345' "$CONF" || echo 'addnode=treenode.net:12345' >> "$CONF"
grep -qx 'addnode=skydoge.org:12345' "$CONF" || echo 'addnode=skydoge.org:12345' >> "$CONF"

if command -v skydoged >/dev/null 2>&1; then
  if ! pgrep -x skydoged >/dev/null 2>&1; then
    skydoged -daemon
  fi
else
  echo "skydoged was not found. Build it with tools/build-skydoged-raspi.sh. See docs/install-skydoged-raspi.md." >&2
fi

mkdir -p "$HOME/.config/systemd/user"
cat > "$HOME/.config/systemd/user/skydoge-web.service" << EOF
[Unit]
Description=Skydoge local web wallet
After=network.target

[Service]
Type=simple
WorkingDirectory=$DEST
ExecStart=$(command -v node) $DEST/server.js
Restart=on-failure
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=default.target
EOF

if [ -f "$DEST/tools/skydoge-watcher.sh" ]; then
  cat > "$HOME/.config/systemd/user/skydoge-watcher.service" << EOF
[Unit]
Description=Skydoge node watcher
After=network-online.target

[Service]
Type=simple
ExecStart=/bin/sh $DEST/tools/skydoge-watcher.sh
Restart=always
RestartSec=10

[Install]
WantedBy=default.target
EOF
fi

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload
  systemctl --user enable --now skydoge-web.service
  if [ -f "$HOME/.config/systemd/user/skydoge-watcher.service" ]; then
    systemctl --user enable --now skydoge-watcher.service
  fi
else
  nohup node "$DEST/server.js" >/tmp/skydoge-web.log 2>&1 &
fi

mkdir -p "$HOME/.local/share/applications"
cat > "$HOME/.local/share/applications/skydoge-wallet.desktop" << EOF
[Desktop Entry]
Type=Application
Name=Skydoge Wallet
Comment=Open the local Skydoge wallet page
Exec=xdg-open http://127.0.0.1:$PORT/
Icon=applications-internet
Terminal=false
Categories=Network;Finance;
EOF

echo "Skydoge wallet page: http://127.0.0.1:$PORT/"
echo "A new wallet is created by skydoged only when ~/.skydoge/wallet.dat does not already exist."
echo "Back up that file. This installer never prints or uploads it."
