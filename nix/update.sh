#!/usr/bin/env bash
# graylog-update — bump pinned versions and hashes in nix/pkgs/**/package.nix.
#
# Version discovery:
#   Open server lines     Maven Central metadata (every point release)
#   Enterprise / DataNode lockstep with the Open line, tarball HEAD-probed
#   Sidecar / Collector / Beats GitHub releases API (+ a build-fix loop for vendorHash)
#   Forwarder             no public index — bump with --forwarder-version
#   Plugins               maintained by hand (upstreams tag by target server version)
#
# Usage:
#   nix run .#update -- --check                     drift report, touches nothing
#   nix run .#update                                update all, rebuild what changed
#   nix run .#update -- --only datanode --line 71   one family, one revision
#   nix run .#update -- --forwarder-version 7.9     explicit forwarder bump

set -euo pipefail

MAVEN_META="https://repo1.maven.org/maven2/org/graylog2/graylog2-server/maven-metadata.xml"
URL_OPEN="https://packages.graylog2.org/releases/graylog/graylog-%s.tgz"
URL_ENT="https://packages.graylog2.org/releases/graylog-enterprise/graylog-enterprise-%s.tgz"
URL_DN="https://downloads.graylog.org/releases/graylog-datanode/graylog-datanode-%s-%s.tgz"
URL_FWD="https://downloads.graylog.org/releases/cloud/forwarder/%s/graylog-forwarder-%s-bin.tar.gz"
URL_GH="https://github.com/%s/archive/refs/tags/%s.tar.gz"
FAKE_HASH="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

MODE=apply
ONLY=all
LINE=all
FWD_VER=
maven_list=""

warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case $1 in
  --check) MODE=check ;;
  --only)
    ONLY=${2:?--only needs a family}; shift
    ;;
  --line)
    LINE=${2:?--line needs 63|70|71|72}; shift
    ;;
  --forwarder-version)
    FWD_VER=${2:?--forwarder-version needs a version}; shift
    ;;
  -h | --help) usage ;;
  *) die "unknown argument: $1 (see --help)" ;;
  esac
  shift
done

case $ONLY in
all | server | enterprise | datanode | forwarder | sidecar | collector | beats) ;;
*) die "--only must be one of server|enterprise|datanode|forwarder|sidecar|collector|beats" ;;
esac
case $LINE in
all | 63 | 70 | 71 | 72) ;;
*) die "--line must be one of 63|70|71|72" ;;
esac

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "run from a checkout of nix-graylog"
cd "$ROOT"

CHANGED=()
ok() { printf '  %-26s %s\n' "$1" "$2"; }
drift() { printf '  %-26s %s -> %s\n' "$1" "$2" "$3"; }

in_scope() { [ "$ONLY" = all ] || [ "$ONLY" = "$1" ]; }
line_scope() { [ "$LINE" = all ] || [ "$LINE" = "$1" ]; }

# --- package.nix field editors ------------------------------------------------

cur_ver() { sed -nE 's/^[[:space:]]*version = "([^"]+)";.*/\1/p' "$1" | head -n1; }
cur_osh() { sed -nE 's/^[[:space:]]*opensearchVersion = "([^"]+)";.*/\1/p' "$1" | head -n1; }

# '|' delimiter: SRI hashes are base64 and contain '/', which would truncate
# a '/'-delimited 's' expression ("unknown option to 's'")
set_ver() { sed -Ei "s|^([[:space:]]*version = \")[^\"]*(\".*)$|\1$2\2|" "$1"; }
set_osh() { sed -Ei "s|^([[:space:]]*opensearchVersion = \")[^\"]*(\".*)$|\1$2\2|" "$1"; }
set_hash() { sed -Ei "s|^([[:space:]]*hash = \")[^\"]*(\".*)$|\1$2\2|" "$1"; }
set_rev() { sed -Ei "s|^([[:space:]]*gitRev = \")[^\"]*(\".*)$|\1$2\2|" "$1"; }
set_vend() { sed -Ei "s|^([[:space:]]*vendorHash = \")[^\"]*(\".*)$|\1$2\2|" "$1"; }
# restrict to the hashes = { ... }; block: the datanode package.nix has a
# second system-keyed attrset (graylogDatanodeArchs) that must not be touched
set_hash_key() { sed -Ei "/hashes = \\{/,/\\};/s|(\"$2\" = \")[^\"]*(\".*)$|\1$3\2|" "$1"; }

# --- version discovery --------------------------------------------------------

maven_versions() {
  if [ -z "$maven_list" ]; then
    maven_list=$(curl -fsSL --retry 3 --max-time 60 "$MAVEN_META" |
      grep -oE '<version>[^<]+</version>' |
      sed -e 's/<version>//' -e 's#</version>##') || true
    [ -n "$maven_list" ] || die "could not fetch $MAVEN_META"
  fi
}

# latest stable point release of a server line (e.g. 6.3)
latest_open() {
  maven_versions
  local rx="${1//./\\.}"
  printf '%s\n' "$maven_list" | grep -E "^${rx}\.[0-9]+$" | sort -V | tail -n1 || true
}

line_short() {
  case $1 in
  63) echo 6.3 ;;
  70) echo 7.0 ;;
  71) echo 7.1 ;;
  72) echo 7.2 ;;
  esac
}

gh_api() { curl -fsSL --retry 3 --max-time 60 "https://api.github.com$1"; }

# --- hashing ------------------------------------------------------------------

sri() { nix store prefetch-file --json --hash-type sha256 "$1" | jq -r .hash; }
sri_unpack() { nix store prefetch-file --json --unpack --hash-type sha256 "$1" | jq -r .hash; }

# SRI hash + store path of a tarball ("hash<TAB>path")
prefetch() { nix store prefetch-file --json --hash-type sha256 "$1" | jq -r '[.hash, .storePath] | @tsv'; }

http_ok() { curl -fsIL --retry 3 --max-time 60 -o /dev/null "$1"; }

# --- per-family updaters ------------------------------------------------------

update_open_cell() { # line file attr
  in_scope server || return 0
  line_scope "$1" || return 0
  local short want cur hash
  short=$(line_short "$1")
  want=$(latest_open "$short")
  [ -n "$want" ] || {
    warn "no Maven Central release found for Open line $short"
    return 0
  }
  cur=$(cur_ver "$2")
  if [ "$cur" = "$want" ]; then
    ok "$3" "up to date ($cur)"
    return 0
  fi
  drift "$3" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  hash=$(sri "${URL_OPEN/\%s/$want}")
  set_ver "$2" "$want"
  set_hash "$2" "$hash"
  CHANGED+=("$3")
}

update_ent_cell() { # line file attr
  in_scope enterprise || return 0
  line_scope "$1" || return 0
  local short want cur url hash
  short=$(line_short "$1")
  want=$(latest_open "$short")
  [ -n "$want" ] || return 0
  cur=$(cur_ver "$2")
  if [ "$cur" = "$want" ]; then
    ok "$3" "up to date ($cur)"
    return 0
  fi
  url=${URL_ENT/\%s/$want}
  if ! http_ok "$url"; then
    warn "enterprise $want not published yet, keeping $cur"
    ok "$3" "stays on $cur"
    return 0
  fi
  drift "$3" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  hash=$(sri "$url")
  set_ver "$2" "$want"
  set_hash "$2" "$hash"
  CHANGED+=("$3")
}

update_dn_cell() { # line file attr
  in_scope datanode || return 0
  line_scope "$1" || return 0
  local short want cur ux ua rx ax osh
  short=$(line_short "$1")
  want=$(latest_open "$short")
  [ -n "$want" ] || return 0
  cur=$(cur_ver "$2")
  if [ "$cur" = "$want" ]; then
    ok "$3" "up to date ($cur)"
    return 0
  fi
  ux=${URL_DN/\%s/$want}
  ux=${ux/\%s/linux-x64}
  ua=${URL_DN/\%s/$want}
  ua=${ua/\%s/linux-aarch64}
  if ! http_ok "$ux" || ! http_ok "$ua"; then
    warn "datanode $want not published for both arches yet, keeping $cur"
    ok "$3" "stays on $cur"
    return 0
  fi
  drift "$3" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  rx=$(prefetch "$ux")
  ax=$(prefetch "$ua")
  osh=$(tar -tzf "${rx#*$'\t'}" | grep -oE 'dist/opensearch-[0-9.]+-linux-x64' | head -n1 |
    sed -e 's#dist/opensearch-##' -e 's#-linux-x64$##') || true
  [ -n "$osh" ] || die "could not read the bundled OpenSearch version from the $want tarball"
  set_ver "$2" "$want"
  set_osh "$2" "$osh"
  set_hash_key "$2" x86_64-linux "${rx%%$'\t'*}"
  set_hash_key "$2" aarch64-linux "${ax%%$'\t'*}"
  CHANGED+=("$3")
}

update_forwarder() {
  in_scope forwarder || return 0
  local file=nix/pkgs/graylog-forwarder-7/package.nix
  local attr=graylog-forwarder_7
  local cur want url hash
  cur=$(cur_ver "$file")
  if [ -z "$FWD_VER" ]; then
    ok "$attr" "$cur (no public index — pass --forwarder-version to bump)"
    return 0
  fi
  want=$FWD_VER
  if [ "$cur" = "$want" ]; then
    ok "$attr" "up to date ($cur)"
    return 0
  fi
  url=${URL_FWD//\%s/$want}
  if ! http_ok "$url"; then
    die "no forwarder tarball at $url"
  fi
  drift "$attr" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  hash=$(sri "$url")
  set_ver "$file" "$want"
  set_hash "$file" "$hash"
  CHANGED+=("$attr")
}

fix_vendor() { # attr file — fakeHash round-trip to discover the real vendorHash
  local attr=$1 file=$2 old logf got
  old=$(sed -nE 's/^[[:space:]]*vendorHash = "([^"]+)".*/\1/p' "$file" | head -n1)
  set_vend "$file" "$FAKE_HASH"
  logf=$(mktemp)
  if nix build ".#$attr" --no-link >"$logf" 2>&1; then
    rm -f "$logf"
    return 0
  fi
  got=$(sed -nE 's/^[[:space:]]*got:[[:space:]]+(sha256-[A-Za-z0-9+/=]+).*/\1/p' "$logf" | head -n1)
  rm -f "$logf"
  if [ -n "$got" ]; then
    set_vend "$file" "$got"
    nix build ".#$attr" --no-link
  else
    warn "could not determine vendorHash for $attr (kept the old value $old)"
    set_vend "$file" "$old"
    return 1
  fi
}

update_go_pkg() { # repo attr file family
  in_scope "$4" || return 0
  local want cur rev hash
  want=$(gh_api "/repos/$1/releases/latest" | jq -r .tag_name || true)
  if [ -z "$want" ] || [ "$want" = null ]; then
    warn "no GitHub release found for $1"
    return 0
  fi
  cur=$(cur_ver "$3")
  if [ "$cur" = "$want" ]; then
    ok "$2" "up to date ($cur)"
    return 0
  fi
  drift "$2" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  rev=$(gh_api "/repos/$1/commits/$want" | jq -r .sha | cut -c1-7)
  gh_url=${URL_GH/\%s/$1}
  hash=$(sri_unpack "${gh_url/\%s/$want}")
  set_ver "$3" "$want"
  set_rev "$3" "$rev"
  set_hash "$3" "$hash"
  if fix_vendor "$2" "$3"; then
    CHANGED+=("$2")
  fi
}

update_beats() {
  in_scope beats || return 0
  local file=nix/pkgs/beats-9/package.nix
  local want cur hash url
  # 9.x line only: the suite is pinned to the 9 major, ignore newer majors
  want=$(gh_api "/repos/elastic/beats/releases/latest" |
    jq -r '.tag_name | select(test("^v9\\."))' || true)
  if [ -z "$want" ]; then
    warn "no 9.x GitHub release found for elastic/beats"
    return 0
  fi
  want=${want#v}
  cur=$(cur_ver "$file")
  if [ "$cur" = "$want" ]; then
    ok "beats" "up to date ($cur)"
    return 0
  fi
  drift "beats" "$cur" "$want"
  [ "$MODE" = apply ] || return 0
  url="https://github.com/elastic/beats/archive/refs/tags/v${want}.tar.gz"
  hash=$(sri_unpack "$url")
  set_ver "$file" "$want"
  set_hash "$file" "$hash"
  # one shared vendorHash for the whole suite — fixing it via one attr
  # fixes the single let-binding in the file
  if fix_vendor filebeat_9 "$file"; then
    CHANGED+=(filebeat_9 metricbeat_9 auditbeat_9 heartbeat_9 packetbeat_9)
  fi
}

# --- main ---------------------------------------------------------------------

printf 'graylog-update (%s)\n' "$MODE"

for line in 63 70 71 72; do
  update_open_cell "$line" "nix/pkgs/graylog-$line/package.nix" "graylog_$line"
done
for line in 63 70 71 72; do
  update_ent_cell "$line" "nix/pkgs/graylog-enterprise-$line/package.nix" "graylog-enterprise_$line"
done
for line in 63 70 71 72; do
  update_dn_cell "$line" "nix/pkgs/graylog-datanode-$line/package.nix" "graylog-datanode_$line"
done
update_forwarder
update_go_pkg Graylog2/collector-sidecar graylog-sidecar nix/pkgs/graylog-sidecar/package.nix sidecar
update_go_pkg Graylog2/collector graylog-collector nix/pkgs/graylog-collector/package.nix collector
update_beats

if [ "$MODE" = apply ]; then
  if [ "${#CHANGED[@]}" -gt 0 ]; then
    printf '==> rebuilding %s updated package(s)\n' "${#CHANGED[@]}"
    for attr in "${CHANGED[@]}"; do
      case $attr in
      graylog-datanode_*)
        if [ "$(uname -s)" != Linux ]; then
          ok "$attr" "updated (DataNode builds on Linux only — run 'nix flake check' there)"
          continue
        fi
        ;;
      esac
      printf '  building %s ...\n' "$attr"
      nix build ".#$attr" --no-link --print-out-paths
    done
    printf '==> updated: %s\nreview the diff, then finish with: nix flake check\n' "${CHANGED[*]}"
  else
    printf '==> everything already up to date\n'
  fi
else
  printf '==> check mode: no changes were made\n'
fi
