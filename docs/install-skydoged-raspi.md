# Install skydoged on Raspberry Pi

Official Skydoge downloads are built for x86_64. A Raspberry Pi needs an ARM build. These steps build tag `v0.45.3b` (`48a3e584`) from the official source and install only the node and CLI.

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
./configure --disable-tests --disable-bench --with-incompatible-bdb --with-gui=no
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
