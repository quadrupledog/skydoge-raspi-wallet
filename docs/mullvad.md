# Mullvad and this Raspberry Pi wallet

You can skip this page. The wallet works without Mullvad.

Mullvad is a paid VPN app. It is separate from Skydoge. This repository does not contain an account number, a device name, or a VPN key. You log into Mullvad yourself, on the Pi, after you install Mullvad from Mullvad's own website.

On this setup, Mullvad VPN is installed as a normal system service. It starts with the Pi and connects automatically. Skydoge then uses that tunnel for its outbound peer connections. The wallet screen stays on the Pi.

## What goes through the VPN

`skydoged` is configured with `listen=0`. It does not accept incoming internet connections. It only opens outbound connections to the Skydoge network, including the seed nodes `treenode.net:12345` and `skydoge.org:12345`.

While Mullvad is connected, those outbound connections leave through the VPN. The relay location used here is Germany, over WireGuard, with quantum resistance turned on. IPv6 is off. Multihop is off. Mullvad's default DNS is used, with no ad, tracker, or malware filter enabled.

Other people see the VPN exit, not the Pi's home address, for those outbound peer connections.

## What does not go through the VPN

The web wallet listens only on `127.0.0.1:3456`. The node RPC listens only on `127.0.0.1:9325`. Those are local loopback addresses. Opening the wallet page on the Pi does not publish it through Mullvad, and it does not require a Mullvad login.

Local network sharing is set to block. Another computer on the same home network cannot reach the Pi's services while the VPN is connected. Use the page on the Pi itself, or an SSH tunnel, instead of opening the wallet port on the LAN.

## If the VPN drops

Lockdown mode is off. If Mullvad disconnects, the Pi is allowed to use the normal network connection until autoconnect brings the tunnel back. Skydoge can keep running, but its outbound peers are no longer hidden by the VPN during that gap.

To match the stricter behavior, turn lockdown on in the Mullvad app after you have logged in yourself:

```sh
mullvad lockdown-mode set on
```

Do not put the account number in a script, a config file in this repository, or a screenshot.

## Install order

1. Install Mullvad from Mullvad's own instructions and log in locally. This repository cannot do that for you.
2. Build `skydoged` with `tools/build-skydoged-raspi.sh`.
3. Run `install.sh`.

The installer never calls `mullvad account login` and never reads an account number.
