#!/usr/bin/env bash
# What this defends: the script fleet-macnames builds runs as root on other
# people's laptops, started by launchd, with nobody watching and no way to
# try it here — the workstation is Linux and the target is macOS (D44). This
# runs the built script against stand-ins for the three macOS tools it calls,
# and checks the things that would be expensive to learn from a Mac: that the
# right Mac gets the right name, that a Mac it does not know is left alone,
# and that the archive carries no serial number.
#
# It also checks the half that never leaves the workstation: serials are
# encrypted on the way in, and a Mac with no serial is reported, not skipped
# in silence.
#
#   tests/macnames.sh          (no root needed)
#
cd "$(dirname "$0")" || exit 1
# shellcheck source=tests/lib.sh
. ./lib.sh

tool=$(need_built ../result-macnames-tool/bin/fleet-macnames \
    "nix build .#fleet-macnames -o result-macnames-tool") || exit 1
tool=$(realpath "$tool")
agekeygen=$(need_built ../result-age/bin/age-keygen "nix build nixpkgs#age -o result-age") || exit 1
unzip=$(need_built ../result-unzip/bin/unzip "nix build nixpkgs#unzip -o result-unzip") || exit 1
agekeygen=$(realpath "$agekeygen")
unzip=$(realpath "$unzip")

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# A throwaway repository with its own administrator identity, so nothing here
# needs, reads or could damage the real one.
repo=$tmp/repo
mkdir -p "$repo/fleet"
git -C "$repo" init -q
"$agekeygen" -o "$tmp/key.txt" 2>/dev/null
pub=$("$agekeygen" -y "$tmp/key.txt")
cat >"$repo/.sops.yaml" <<YAML
creation_rules:
  - path_regex: ^fleet/secrets/[^/]+\.yaml$
    age: $pub
YAML
cat >"$repo/fleet/inventory.nix" <<'NIX'
{
  people = { };
  devices = { };
  macs = {
    "mac-a" = { model = "m"; assignedTo = "a"; };
    "mac-b" = { model = "m"; assignedTo = "b"; };
    "mac-c" = { model = "m"; assignedTo = "c"; };
  };
}
NIX
export SOPS_AGE_KEY_FILE=$tmp/key.txt
cd "$repo" || exit 1

SERIAL_A=TESTSERIALA1
SERIAL_B=TESTSERIALB2

step "add: serials go in encrypted"
if printf '%s\n' "$SERIAL_A" | "$tool" add mac-a >/dev/null 2>&1; then
    pass "add mac-a"
else
    fail "add mac-a"
fi
# Lower case and no trailing newline: both are how a paste arrives.
if printf 'testserialb2' | "$tool" add mac-b >/dev/null 2>&1; then
    pass "add mac-b, lower case, no newline"
else
    fail "add mac-b, lower case, no newline"
fi
if grep -q 'ENC\[AES256_GCM' fleet/secrets/mac-a.yaml &&
    ! grep -rq "$SERIAL_A" fleet/secrets/; then
    pass "the file is encrypted and the serial is not in it"
else
    fail "the file is encrypted and the serial is not in it"
fi

step "add: refuses what it should"
if printf 'X\n' | "$tool" add mac-z >/dev/null 2>&1; then
    fail "a Mac that is not in the inventory is refused"
else
    pass "a Mac that is not in the inventory is refused"
fi
if printf 'not a serial!\n' | "$tool" add mac-c >/dev/null 2>&1; then
    fail "something that is not a serial is refused"
else
    pass "something that is not a serial is refused"
fi
before=$(sha256sum fleet/secrets/mac-a.yaml)
if printf 'OTHERSERIAL9\n' | "$tool" add mac-a >/dev/null 2>&1; then
    fail "an existing file is not overwritten without --replace"
elif [[ $(sha256sum fleet/secrets/mac-a.yaml) == "$before" ]]; then
    pass "an existing file is not overwritten without --replace"
else
    fail "an existing file is not overwritten without --replace"
fi

step "build: the archive"
out=$("$tool" build -o "$tmp/names.zip" 2>&1)
if [[ -s $tmp/names.zip ]]; then pass "build wrote an archive"; else fail "build wrote an archive: $out"; fi
if grep -q 'mac-c' <<<"$out" && grep -q 'NOT in it' <<<"$out"; then
    pass "the Mac with no serial is reported"
else
    fail "the Mac with no serial is reported"
fi
mkdir "$tmp/x"
"$unzip" -q "$tmp/names.zip" -d "$tmp/x"
script=$tmp/x/fleet-macname
if [[ $(ls "$tmp/x") == fleet-macname && -x $script ]]; then
    pass "it holds one executable, fleet-macname"
else
    fail "it holds one executable, fleet-macname"
fi
if grep -q "$SERIAL_A\|$SERIAL_B" "$script"; then
    fail "no serial number in the archive"
else
    pass "no serial number in the archive"
fi
if grep -q '@TABLE@' "$script"; then
    fail "the placeholder is gone"
else
    pass "the placeholder is gone"
fi
"$tool" build -o "$tmp/again.zip" >/dev/null 2>&1
same_file "$tmp/names.zip" "$tmp/again.zip" "building twice gives the same bytes"

step "the script, against stand-ins for ioreg, shasum, scutil and logger"
stub=$tmp/stub
state=$tmp/state
mkdir "$stub" "$state"
cat >"$stub/ioreg" <<'SH'
#!/bin/sh
printf '    "IOPlatformSerialNumber" = "%s"\n' "$FAKE_SERIAL"
SH
cat >"$stub/shasum" <<'SH'
#!/bin/sh
exec sha256sum
SH
cat >"$stub/scutil" <<'SH'
#!/bin/sh
case "$1" in
    --get) cat "$STATE/$2" 2>/dev/null || exit 1 ;;
    --set) printf '%s\n' "$3" >"$STATE/$2"; echo "$2" >>"$STATE/sets" ;;
esac
SH
cat >"$stub/logger" <<'SH'
#!/bin/sh
exit 0
SH
chmod +x "$stub"/*
# The script pins PATH to where macOS keeps these tools. That line is the one
# thing changed here; everything else runs as shipped.
sed "s|^PATH=.*|PATH=$stub:\$PATH|" "$script" >"$tmp/under-test"
grep -q "^PATH=$stub" "$tmp/under-test" || fail "could not point the script at the stand-ins"

run() { FAKE_SERIAL=$1 STATE=$state sh "$tmp/under-test" >/dev/null 2>&1; }
names() { cat "$state/ComputerName" "$state/LocalHostName" "$state/HostName" 2>/dev/null | sort -u; }

echo "Olegs-MacBook-Air" >"$state/ComputerName"
if run "$SERIAL_A" && [[ $(names) == mac-a ]]; then
    pass "a known Mac gets its name, all three of them"
else
    fail "a known Mac gets its name, all three of them"
fi
: >"$state/sets"
if run "$SERIAL_A" && [[ ! -s $state/sets ]]; then
    pass "a second run changes nothing"
else
    fail "a second run changes nothing"
fi
echo "Renamed-By-Hand" >"$state/ComputerName"
if run "$SERIAL_A" && [[ $(names) == mac-a && $(cat "$state/sets") == ComputerName ]]; then
    pass "a name changed by hand is put back, and only that one is written"
else
    fail "a name changed by hand is put back, and only that one is written"
fi
if run "$SERIAL_B" && [[ $(names) == mac-b ]]; then
    pass "the other Mac gets the other name"
else
    fail "the other Mac gets the other name"
fi
: >"$state/sets"
echo "Someones-Own-Mac" | tee "$state/ComputerName" "$state/LocalHostName" >"$state/HostName"
if run "UNKNOWNSERIAL" && [[ ! -s $state/sets && $(names) == Someones-Own-Mac ]]; then
    pass "a Mac that is not in the table is left alone, without failing"
else
    fail "a Mac that is not in the table is left alone, without failing"
fi
if run ""; then
    fail "no serial number is an error"
else
    pass "no serial number is an error"
fi

step "build: refuses what it should"
printf '%s\n' "$SERIAL_A" | "$tool" add mac-c >/dev/null 2>&1
if "$tool" build -o "$tmp/dup.zip" >/dev/null 2>&1; then
    fail "two Macs with one serial is refused"
else
    pass "two Macs with one serial is refused"
fi
if SOPS_AGE_KEY_FILE=$tmp/absent "$tool" build -o "$tmp/nokey.zip" >/dev/null 2>&1; then
    fail "no administrator key is refused"
else
    pass "no administrator key is refused"
fi

finish
