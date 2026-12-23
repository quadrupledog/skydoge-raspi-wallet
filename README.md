# Skydoge Raspberry Pi wallet

Unofficial local web interface for a Skydoge Core node on Raspberry Pi, plus a tool that converts a `wallet.dat` from Berkeley DB 5.3 to the Berkeley DB 4.8 format expected by official Skydoge-Qt on macOS.

This is not a standalone wallet. It talks to `skydoged` on the same machine. It is not affiliated with the Skydoge developers.

This interface can spend coins. It is a hot-wallet screen. Use it only on a machine you control, and only over localhost.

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
