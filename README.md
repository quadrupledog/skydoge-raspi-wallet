# Skydoge Raspberry Pi wallet

This is a local wallet page for Skydoge on a Raspberry Pi. It is unofficial. It is not a wallet by itself. It shows the wallet that the Skydoge program on the same Pi is holding.

The page can send coins. Use it only on a Pi you control. Do not put your password or private key into a website, a chat, or this GitHub repository.

## Will this give me my own safe wallet?

It gives you your own new wallet on the Pi. GitHub does not send you a wallet, and it never sees your keys.

It is not the safest kind of wallet. The page can send coins, and the wallet file sits on a computer that is online. That is fine for learning and for small amounts. For a large amount, keep the backup offline and do not leave the wallet open.

Before you trust it with coins, check these three things:

1. The Terminal finished without a red error.
2. `http://127.0.0.1:3456/` opens on the Pi and shows a balance of 0.
3. You copied `~/.skydoge/wallet.dat` to a USB stick, unplugged the stick, and put it somewhere safe.

If the copy command fails, the backup was not made. Change `YOUR-USB` to the real name of the stick, or the coins can be lost with the Pi.

## Start here

You need a Raspberry Pi with Raspberry Pi OS, an internet connection, and a few hours of free time. The first build is slow. Leave the Terminal open until it says it is installed.

1. Open Terminal.
2. Copy this whole block and press Enter:

```sh
sudo apt update
sudo apt install -y git nodejs npm build-essential libtool autotools-dev automake pkg-config \
  libssl-dev libevent-dev bsdmainutils python3 libboost-system-dev \
  libboost-filesystem-dev libboost-chrono-dev libboost-program-options-dev \
  libboost-thread-dev libboost-test-dev libminiupnpc-dev libdb-dev libdb++-dev
git clone https://github.com/quadrupledog/skydoge-raspi-wallet.git
cd skydoge-raspi-wallet
tools/build-skydoged-raspi.sh
export PATH="$HOME/.local/bin:$PATH"
sh install.sh
```

3. When it finishes, open the browser on the Pi and go to:

```text
http://127.0.0.1:3456/
```

4. Copy the wallet file to a USB stick and keep that stick somewhere safe:

```sh
cp ~/.skydoge/wallet.dat /media/$USER/YOUR-USB/skydoge-wallet-backup.dat
```

Replace `YOUR-USB` with the name of your stick. If that file is lost, the coins in this new wallet are lost. The page does not show your private key, and you should not ask a website to do that either.

The first start creates a new empty wallet. It does not contain coins from an old wallet. An old wallet has to be copied onto the Pi separately, and only while Skydoge is stopped.

Mullvad VPN is optional. Skip it until the wallet page opens. A plain explanation is in [docs/mullvad.md](docs/mullvad.md).

Words you will see:

| Word | Meaning |
| --- | --- |
| Terminal | The black text window where you paste the commands. |
| `skydoged` | The Skydoge program that talks to the network and stores the wallet. |
| `wallet.dat` | The file that holds the wallet. Back this up. |
| `127.0.0.1` | This Pi only. The page is not open to the internet. |

## Design preview

These screenshots show the layout of every tab. The numbers, addresses, and peer locations are examples, not a real wallet. Screenshot previews like this are common in a project README.

| Dashboard | Wallet | Send |
| --- | --- | --- |
| ![Dashboard](docs/previews/dashboard.png) | ![Wallet](docs/previews/wallet.png) | ![Send](docs/previews/send.png) |
| Receive | Transactions | Blockchain |
| ![Receive](docs/previews/receive.png) | ![Transactions](docs/previews/transactions.png) | ![Blockchain](docs/previews/blockchain.png) |
| Sidechains | News | Node Map |
| ![Sidechains](docs/previews/sidechain.png) | ![News](docs/previews/news.png) | ![Node Map](docs/previews/nodemap.png) |

## What is included

- A local web UI for balance, receive, send, transactions, chain status, sidechains, CoinNews, and a node map.
- `tools/convert-wallet-bdb.sh`, which rewrites the wallet database format without printing or changing keys.

## What is not included

- No wallet file.
- No private keys, seed phrases, RPC passwords, or node cookies.
- No Berkeley DB binaries. The 4.8 tools have their own license and must be built locally.
- No open RPC console. The page can call only a fixed list of wallet and chain methods.

## One-click install

On a Raspberry Pi that already has `skydoged` and Node.js:

```sh
curl -fsSL https://raw.githubusercontent.com/quadrupledog/skydoge-raspi-wallet/main/install.sh | sh
```

The installer puts the web page on this machine, starts it at `http://127.0.0.1:3456/`, and adds a Skydoge Wallet menu item. It does not replace an existing `wallet.dat` and it never prints private keys. If no wallet file exists, `skydoged` creates a new empty one the first time it starts.

Official Skydoge downloads are not built for Raspberry Pi. Build `skydoged` for the Pi first, then run the installer. The ARM steps are in [docs/install-skydoged-raspi.md](docs/install-skydoged-raspi.md).

Mullvad VPN is separate from the wallet. On this setup it hides the node's outbound peers, while the wallet page stays on localhost. No Mullvad account is included. See [docs/mullvad.md](docs/mullvad.md).

## Run the web UI

1. Build or install Skydoge Core for your Pi and start `skydoged`.
2. Leave `rpcuser` and `rpcpassword` unset so the node creates `~/.skydoge/.cookie`. See `deploy/skydoge.conf.example`.
3. Install and start this UI:

```sh
npm install
npm start
```

4. Open `http://127.0.0.1:3456/` on the Pi.

The server binds to `127.0.0.1` by default. Do not expose it to the network. If you need it from another computer, use an SSH tunnel:

```sh
ssh -L 3456:127.0.0.1:3456 pi@your-pi
```

If the wallet is encrypted, unlock it in `skydoge-cli` before sending. This UI will not accept a passphrase.

## Convert a wallet for Mac

Stop Skydoge first. Work on a copy, never on the live `wallet.dat`.

```sh
cp ~/.skydoge/wallet.dat /tmp/wallet-copy.dat
chmod 600 /tmp/wallet-copy.dat
DB48_LOAD=/path/to/db-4.8/bin/db_load \
  tools/convert-wallet-bdb.sh /tmp/wallet-copy.dat ./wallet-mac.dat
```

Copy `wallet-mac.dat` to the Mac with a USB drive or another channel you trust. On the Mac, place it in the Skydoge data directory only after quitting Skydoge-Qt, and keep your own backup of both files.

Build Berkeley DB 4.8 yourself. Do not download a random `db_load` binary. The source tarball used by Bitcoin-derived builds is `db-4.8.30.NC.tar.gz`, SHA-256 `12edc0df75bf9abd7f82f821795bcee50f42cb2e5f76a6a281b85732798364ef`.

The converter refuses to overwrite an output file, refuses to read the live wallet, and sets the output to mode `600`. An encrypted wallet stays encrypted. The script never asks for the passphrase.

## Publishing checklist

Before pushing this repository:

- Do not add `wallet.dat`, `~/.skydoge`, logs, or `.env`.
- Do not add screenshots that show an address, balance, or transaction.
- Run a search for your own addresses and passwords.

## License

MIT. See `LICENSE`. Skydoge, its logo, and Berkeley DB are covered by their own terms.
