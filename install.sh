#!/usr/bin/env bash
#
# bazzite-ryoku: Ryoku (Hyprland) pe Bazzite.
#
# Bazzite e un sistem imutabil (rpm-ostree), asa ca installerul oficial Ryoku
# refuza sa ruleze pe el. Scriptul asta nu modifica sistemul pornit: construieste
# local o imagine noua "Bazzite-ul tau + pachetele Fedora ale Ryoku" si porneste
# pe ea cu rpm-ostree. Imaginea veche ramane in meniul de boot.
#
#   curl -fsSL <url>/install.sh | bash               instaleaza sau actualizeaza
#   curl -fsSL <url>/install.sh | bash -s -- --undo  revine la Bazzite-ul original
#
# Neoficial: Ryoku nu suporta Bazzite. Foloseste-l pe propriul risc.
set -euo pipefail

IMAGE=localhost/bazzite-ryoku:latest
STATE=/etc/bazzite-ryoku
RYOKU_FPR=EB6D3C0F55A7B3CABA6B2838847B274F025DD6E3

say() { printf '\033[38;2;242;86;35m==>\033[0m %s\n' "$*"; }
die() { printf 'bazzite-ryoku: %s\n' "$*" >&2; exit 1; }

# The Containerfile build step. It runs inside the image, where dnf can write
# to /usr, and repeats what the official Ryoku installer does on Fedora:
# signed [ryoku] repo, the restricted COPRs, then the Hyprland package plan.
build_script() {
  cat <<'BUILD'
#!/usr/bin/env bash
set -euo pipefail
fpr="$1"
rel="$(rpm -E %fedora)"
curl -fsSL --retry 3 https://repo.ryoku.dev/stable/fedora/releases | grep -qx "$rel" \
  || { echo "Ryoku nu are pachete pentru Fedora $rel (baza Bazzite-ului tau)." >&2; exit 1; }

work="$(mktemp -d)"
curl -fsSL --retry 3 --proto =https -o "$work/key.asc" \
  https://repo.ryoku.dev/stable/ryoku-release-key.pub.asc
mkdir -m 700 "$work/gnupg"   # /root does not exist in an ostree image build
got="$(GNUPGHOME="$work/gnupg" gpg --batch --show-keys --with-colons "$work/key.asc" | awk -F: '$1=="fpr"{print $10; exit}')"
[[ "$got" == "$fpr" ]] || { echo "cheia Ryoku are amprenta gresita: $got" >&2; exit 1; }
install -Dm644 "$work/key.asc" /etc/pki/rpm-gpg/RPM-GPG-KEY-ryoku
rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-ryoku
cat > /etc/yum.repos.d/ryoku.repo <<'REPO'
[ryoku]
name=Ryoku
baseurl=https://repo.ryoku.dev/stable/fedora/$releasever/x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-ryoku
REPO

git clone -q --depth 1 https://github.com/ryoku-dev/ryoku.git "$work/ryoku"
src="$work/ryoku"
tail -n +2 "$src/fedora/packages/coprs.tsv" | while IFS=$'\t' read -r copr pkgs _; do
  [[ -n "$copr" ]] || continue
  slug="${copr//\//-}"
  base="https://download.copr.fedorainfracloud.org/results/$copr"
  cat > "/etc/yum.repos.d/ryoku-copr-$slug.repo" <<REPO
[ryoku-copr-$slug]
name=Ryoku dependency: $copr
baseurl=$base/fedora-\$releasever-\$basearch/
enabled=1
gpgcheck=1
repo_gpgcheck=0
gpgkey=$base/pubkey.gpg
includepkgs=$pkgs
skip_if_unavailable=1
REPO
done

# Ryoku's own resolver, with the default choices (Hyprland, fish, Nautilus).
# On top of that, Bazzite keeps what it already owns: Firefox (Flatpak),
# kernel modules (xpadneo), the kernel, the login screen, the network stack
# and rollback (ostree instead of snapper).
drops=(
  ryoku-desktop-niri niri xdg-desktop-portal-gnome
  ryoku-desktop-umbriel umbriel xdg-desktop-portal-umbriel
  firefox chromium zen-browser-bin dolphin thunar blesh
  zsh zsh-autosuggestions zsh-history-substring-search zsh-syntax-highlighting ryoku-oh-my-zsh
  xpadneo-dkms dkms kernel-devel kernel-headers snapper sddm iwd
)
args=(--table "$src/fedora/packages/translations.tsv" --lane desktop --lane hyprland)
for p in "${drops[@]}"; do args+=(--drop "$p"); done
weak="$(awk '$1=="Recommends:"{print $2}' "$src/fedora/packages/rpm/ryoku-desktop-hyprland.spec")"
pkgs=()
for p in $(sh "$src/system/packages/resolve" "${args[@]}"); do
  grep -qxF "$p" <<<"$weak" && continue
  rpm -q --whatprovides "$p" &>/dev/null && continue
  pkgs+=("$p")
done
# A compat package keeps two Bazzite packages that Ryoku's dependencies
# would otherwise replace:
# - Hyprland requires xorg-x11-server-Xwayland(x86-64), which Terra's newer
#   Xwayland (same /usr/bin/Xwayland) does not provide.
# - ryoku-desktop requires dkms, and installing dkms makes Bazzite's Logitech
#   wheel driver demand a dkms build of itself that no repository has. The
#   image has no kernel headers, so dkms could never build anything anyway.
spec="$work/compat.spec"
{
  echo "Name: bazzite-ryoku-compat"
  echo "Version: 1"
  echo "Release: 1"
  echo "Summary: Lets Ryoku use what Bazzite already ships"
  echo "License: MIT"
  echo "BuildArch: noarch"
  echo "Provides: dkms"
  if v="$(rpm -q --qf '%{VERSION}-%{RELEASE}' terra-xorg-x11-server-Xwayland 2>/dev/null)"; then
    echo "Provides: xorg-x11-server-Xwayland(x86-64) = $v"
    echo "Requires: terra-xorg-x11-server-Xwayland"
  fi
  if v="$(rpm -q --qf '%{VERSION}' logitech-trueforce 2>/dev/null)"; then
    echo "Provides: dkms-logitech-trueforce = $v"
  fi
  printf '%%description\n%%{summary}.\n%%files\n'
} > "$spec"
dnf5 -y install rpm-build
rpmbuild -bb --define "_topdir $work/rpmbuild" "$spec"
dnf5 -y remove rpm-build
dnf5 -y install "$work"/rpmbuild/RPMS/noarch/bazzite-ryoku-compat-*.rpm
# /usr/local points into /var on ostree, which an image build leaves empty,
# so ryoku-desktop's site mimeapps.list cannot unpack there. A stamp file
# stops its posttrans from rebuilding every initramfs for the Plymouth theme:
# ostree boots the initramfs under /usr/lib/modules, which that never touches.
mkdir -p /var/usrlocal/share/applications /var/lib/ryoku
echo bazzite > /var/lib/ryoku/plymouth-theme.stamp
echo "instalez ${#pkgs[@]} pachete Ryoku"
dnf5 -y install "${pkgs[@]}"
# Gaming extras Bazzite leaves out: the 32-bit GameMode that 32-bit games
# load and the Wine/Proton fixers. (GOverlay is left out: it requires
# Fedora's MangoHud by arch, which would replace Bazzite's newer one.)
dnf5 -y install gamemode.i686 winetricks protontricks

# CoreCtrl is the closest thing to AMD's Windows control panel: clocks,
# voltage, power limit and per-game profiles. Polaris only exposes clock and
# voltage control with this amdgpu feature mask; Bazzite ships kargs this way.
dnf5 -y install corectrl
cat > /usr/lib/bootc/kargs.d/20-bazzite-ryoku-amd.toml <<'KARGS'
# Unlock overclock/undervolt and power limit for CoreCtrl on AMD GPUs.
kargs = ["amdgpu.ppfeaturemask=0xffffffff"]
KARGS

# On Bazzite the system is an image, so a plain "ryoku update" typed in a
# terminal rebuilds it with this script. Anything else, including the
# Hub's calls, still goes to the real CLI.
mv /usr/bin/ryoku /usr/libexec/ryoku-real
cat > /usr/bin/ryoku <<'WRAP'
#!/usr/bin/bash
if [[ $# -eq 1 && $1 == update && -t 0 ]]; then
  exec bash -c 'curl -fsSL https://raw.githubusercontent.com/calianconstantin70-dotcom/bazzite-ryoku/main/install.sh | bash'
fi
exec /usr/libexec/ryoku-real "$@"
WRAP
chmod 755 /usr/bin/ryoku

# Your own system changes: every script in ~/.config/bazzite-ryoku/build.d
# runs here, on every install and update, so they survive both.
for f in /tmp/build.d/*.sh; do
  [[ -e "$f" ]] || continue
  echo "rulez scriptul tau: ${f##*/}"
  bash "$f"
done

# /var in a new image never reaches an existing install, so ship the file in
# /usr and link it into place at boot.
install -Dm644 /var/usrlocal/share/applications/mimeapps.list /usr/share/bazzite-ryoku/mimeapps.list
cat > /usr/lib/tmpfiles.d/bazzite-ryoku.conf <<'TMPF'
d /var/lib/ryoku 0755 root root -
d /var/usrlocal/share/applications 0755 root root -
L+ /var/usrlocal/share/applications/mimeapps.list - - - - /usr/share/bazzite-ryoku/mimeapps.list
TMPF
dnf5 clean all
rm -rf "$work" /var/usrlocal/* /var/lib/ryoku
BUILD
}

current_ref() {
  rpm-ostree status --booted --json \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["deployments"][0].get("container-image-reference",""))'
}

undo() {
  [[ -f $STATE/base-ref ]] || die "nu gasesc imaginea originala in $STATE/base-ref"
  local ref; ref="$(cat "$STATE/base-ref")"
  say "revin la $ref"
  sudo rpm-ostree rebase "$ref"
  say "gata. reporneste ca sa intri iar in Bazzite-ul original"
}

main() {
  [[ $(id -u) -ne 0 ]] || die "ruleaza ca utilizatorul tau, nu ca root (sudo e cerut cand trebuie)"
  [[ $(uname -m) == x86_64 ]] || die "Ryoku are doar pachete x86_64"
  [[ -e /run/ostree-booted ]] && command -v rpm-ostree >/dev/null && command -v podman >/dev/null \
    || die "scriptul asta e doar pentru Bazzite (sau alt sistem Universal Blue)"
  # shellcheck source=/dev/null
  . /etc/os-release
  [[ "${ID:-}" == bazzite ]] || say "atentie: ${PRETTY_NAME:-sistemul tau} nu e Bazzite; continui oricum"

  if [[ ${1:-} == --undo ]]; then undo; return; fi

  # The base is the image Bazzite boots today. On a re-run (update) we are
  # already on our own image, so the saved original wins.
  local ref
  if [[ -f $STATE/base-ref ]]; then
    ref="$(cat "$STATE/base-ref")"
  else
    ref="$(current_ref)"
    [[ $ref == *docker://* ]] || die "nu inteleg imaginea pornita acum: '$ref'"
    sudo mkdir -p "$STATE"
    printf '%s\n' "$ref" | sudo tee "$STATE/base-ref" >/dev/null
  fi
  local base="${ref#*docker://}"
  say "baza: $base"

  # global, not local: the EXIT trap runs after main returns.
  ctx="$(mktemp -d)"
  trap 'rm -rf "$ctx"' EXIT
  build_script > "$ctx/build.sh"
  mkdir -p "$ctx/build.d" "$HOME/.config/bazzite-ryoku/build.d"
  cp "$HOME"/.config/bazzite-ryoku/build.d/*.sh "$ctx/build.d/" 2>/dev/null || true
  cat > "$ctx/Containerfile" <<EOF
FROM $base
COPY build.sh /tmp/build.sh
COPY build.d /tmp/build.d
RUN bash /tmp/build.sh $RYOKU_FPR && rm -rf /tmp/build.sh /tmp/build.d
EOF

  say "construiesc imaginea Bazzite + Ryoku (dureaza 10-30 de minute)"
  sudo podman build --pull=always -t "$IMAGE" "$ctx"

  # rpm-ostree, not bootc switch: bootc refuses deployments with layered
  # packages, which many Bazzite installs have, and rebase keeps them.
  local target="ostree-unverified-image:containers-storage:$IMAGE"
  if [[ "$(current_ref)" == "$target" ]]; then
    say "actualizez sistemul la imaginea noua"
    sudo rpm-ostree upgrade
  else
    say "trec sistemul pe imaginea noua"
    sudo rpm-ostree rebase "$target"
  fi

  # ProtonPlus installs Proton-GE and other Proton builds into Steam. A
  # Flatpak lives outside the image, so it goes in now; failing it is not fatal.
  say "instalez ProtonPlus (Proton-GE pentru Steam)"
  flatpak install -y --noninteractive flathub com.vysp3r.ProtonPlus \
    || say "nu am putut instala ProtonPlus; ruleaza mai tarziu: ujust get-protonplus"

  cat <<EOF

Gata. Reporneste calculatorul. La ecranul de login alege sesiunea "Hyprland".
La prima intrare, Ryoku isi pune singur configuratia.

Pentru FPS mai mare:
  - In Steam > Properties > Launch Options, joaca la 1080p si mareste cu FSR:
      gamescope -w 1920 -h 1080 -W 3840 -H 2160 -F fsr -f -- %command%
  - MangoHud (FPS pe ecran):  mangohud %command%
  - Gaming mode din Ryoku opreste animatiile si blur-ul desktopului.
  - CoreCtrl = panoul de control AMD (frecvente, putere, profile pe joc).

  Actualizare:  ryoku update  (sau ruleaza din nou acelasi script)
  Scripturile tale de sistem:  ~/.config/bazzite-ryoku/build.d/*.sh
  Inapoi la Bazzite-ul original:  bash install.sh --undo
  Ceva nu porneste: alege intrarea veche din meniul de boot, apoi --undo
EOF
}

main "$@"
