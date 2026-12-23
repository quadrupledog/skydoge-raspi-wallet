# Install skydoged on Raspberry Pi

The one-click command in the README installs Node.js, the build tools, `skydoged`, and the wallet page. This page explains that same install.

The official Skydoge download button is for a normal PC, not a Raspberry Pi. The Pi has to build the program from the official source. The version used here is `v0.45.3b`.

This does not create or replace `~/.skydoge/wallet.dat`. Stop `skydoged` before building on a 4 GB Pi, and use one compiler job so the machine does not run out of memory.

## 1. Install build packages

```sh
sudo apt update
sudo apt install -y build-essential libtool autotools-dev automake pkg-config \
  libssl-dev libevent-dev bsdmainutils python3 libboost-system-dev \
  libboost-filesystem-dev libboost-chrono-dev libboost-program-options-dev \
  libboost-thread-dev libboost-test-dev libminiupnpc-dev libdb-dev libdb++-dev git
```

## 2. Build

From this repository:

```sh
tools/build-skydoged-raspi.sh
```

The script clones `https://github.com/skydogenet/mainchain.git`, checks out `v0.45.3b`, applies the small miniupnpc fix required by current Raspberry Pi OS, then configures with:

```sh
./configure --disable-tests --disable-bench --with-incompatible-bdb --with-gui=no --with-miniupnpc
make -j1
```

`--with-incompatible-bdb` is required because Raspberry Pi OS ships Berkeley DB 5.3, not 4.8. A wallet created by this build must be converted before it is opened in official Skydoge-Qt on a Mac. See `tools/convert-wallet-bdb.sh`.

Binaries are installed to `~/.local/bin`. Add that directory to your path if `skydoged` is not found:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

## 3. Start the node and the web wallet

```sh
skydoged -daemon
curl -fsSL https://raw.githubusercontent.com/quadrupledog/skydoge-raspi-wallet/main/install.sh | sh
```

The first start creates a new empty wallet only when `~/.skydoge/wallet.dat` does not already exist. Back that file up. Neither script prints private keys.

## Runtime settings

A new install writes these settings when they are not already present. They match the Raspberry Pi wallet: the node does not accept incoming connections, keeps the database cache small enough for 4 GB of RAM, and uses cookie login on the default RPC port.

| Setting | Value |
| --- | --- |
| server | 1 |
| rpcbind | 127.0.0.1 |
| rpcallowip | 127.0.0.1 |
| rpcport | 9325 |
| rpcworkqueue | 32 |
| rpcthreads | 4 |
| rest | 1 |
| listen | 0 |
| dbcache | 256 |
| addnode | treenode.net:12345 |
| addnode | skydoge.org:12345 |

P2P port 12345 is the chain default and is not overridden. The web page listens on `127.0.0.1:3456` and talks to RPC port 9325. No RPC username or password is stored.

The installer also starts a watcher. It checks the node every 30 seconds, adds the two seed nodes after 6 stalled checks, and restarts `skydoged` after 12 stalled checks.
