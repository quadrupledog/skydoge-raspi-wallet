#!/bin/sh
# Convert a Skydoge wallet.dat from Berkeley DB 5.x to Berkeley DB 4.8.
# Official Skydoge-Qt on macOS expects the 4.8 file format. Raspberry Pi OS
# usually builds the node against the system Berkeley DB 5.3 library.
#
# This script copies the database records. It does not decrypt the wallet,
# does not print keys, and does not modify the input file.
set -eu

usage() {
  echo "Usage: $0 INPUT.dat OUTPUT.dat" >&2
  echo "Set DB_DUMP to the dump tool that can read INPUT (default: db5.3_dump or db_dump)." >&2
  echo "Set DB48_LOAD to a Berkeley DB 4.8 db_load binary. Do not bundle that binary." >&2
  exit 2
}

if [ "${1:-}" = "" ] || [ "${2:-}" = "" ] || [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
fi

INPUT=$1
OUTPUT=$2

if [ ! -f "$INPUT" ]; then
  echo "Input wallet not found." >&2
  exit 1
fi
if [ -e "$OUTPUT" ]; then
  echo "Refusing to overwrite an existing output file." >&2
  exit 1
fi

case "$OUTPUT" in
  *.dat) ;;
  *) echo "Output path must end in .dat" >&2; exit 1 ;;
esac

LIVE=${SKYDOGE_DATADIR:-$HOME/.skydoge}/wallet.dat
if [ -f "$LIVE" ] && [ "$INPUT" -ef "$LIVE" ]; then
  echo "Refusing to read the live wallet. Stop skydoged and convert a copy." >&2
  exit 1
fi

if pgrep -x skydoged >/dev/null 2>&1; then
  echo "skydoged is running. Stop it before converting a wallet from its data directory." >&2
  exit 1
fi

DUMP=${DB_DUMP:-}
if [ -z "$DUMP" ]; then
  if command -v db5.3_dump >/dev/null 2>&1; then
    DUMP=$(command -v db5.3_dump)
  elif command -v db_dump >/dev/null 2>&1; then
    DUMP=$(command -v db_dump)
  else
    echo "No db_dump found. Install db-util or set DB_DUMP." >&2
    exit 1
  fi
fi

LOAD=${DB48_LOAD:-}
if [ -z "$LOAD" ] || [ ! -x "$LOAD" ]; then
  echo "Set DB48_LOAD to an executable Berkeley DB 4.8 db_load." >&2
  echo "Build it yourself from db-4.8.30.NC. Do not commit the source or binary." >&2
  exit 1
fi

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT INT TERM
chmod 700 "$WORKDIR"

cp -- "$INPUT" "$WORKDIR/source.dat"
chmod 600 "$WORKDIR/source.dat"

# Printable dump is the portable format between Berkeley DB versions.
"$DUMP" -p "$WORKDIR/source.dat" > "$WORKDIR/wallet.dump"
chmod 600 "$WORKDIR/wallet.dump"

"$LOAD" -f "$WORKDIR/wallet.dump" "$OUTPUT"
chmod 600 "$OUTPUT"

SOURCE_RECORDS=$("$DUMP" -p "$WORKDIR/source.dat" | awk '/^DATA=/{n++} END{print n+0}')
if command -v db4.8_dump >/dev/null 2>&1 || [ -n "${DB48_DUMP:-}" ]; then
  VERIFY_DUMP=${DB48_DUMP:-$(command -v db4.8_dump)}
  OUTPUT_RECORDS=$("$VERIFY_DUMP" -p "$OUTPUT" | awk '/^DATA=/{n++} END{print n+0}')
  if [ "$SOURCE_RECORDS" != "$OUTPUT_RECORDS" ]; then
    rm -f -- "$OUTPUT"
    echo "Record count mismatch. Output deleted." >&2
    exit 1
  fi
fi

if [ -n "${DB48_VERIFY:-}" ] && [ -x "$DB48_VERIFY" ]; then
  "$DB48_VERIFY" "$OUTPUT" >/dev/null
fi

echo "Converted wallet written with mode 600."
echo "Records seen in source dump: $SOURCE_RECORDS"
echo "Open the output only in Skydoge-Qt. Do not replace a live wallet.dat with it."
