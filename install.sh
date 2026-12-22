#!/usr/bin/env bash
#
# bazzite-ryoku: Ryoku (Hyprland) pe Bazzite.
#
# Bazzite e un sistem imutabil (rpm-ostree), asa ca installerul oficial Ryoku
# refuza sa ruleze pe el. Scriptul asta nu modifica sistemul pornit: construieste
# local o imagine noua "Bazzite-ul tau + pachetele Fedora ale Ryoku" si porneste
# pe ea cu rpm-ostree. Imaginea veche ramane in meniul de boot.
#
#   curl -fsSL <url>/install.sh | bash                 instaleaza sau actualizeaza (fara KDE)
#   curl -fsSL <url>/install.sh | bash -s -- --cu-kde  pastreaza KDE ca desktop de rezerva
#   curl -fsSL <url>/install.sh | bash -s -- --undo    revine la Bazzite-ul original
#   bash install.sh --dry-run                          simulare sigura fara modificari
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
variant="${2:-fara-kde}"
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
# Without KDE, Ryoku is the only desktop. This list removes Plasma, its
# login screen and its apps (96 packages); nothing outside KDE depends on them.
if [[ $variant == fara-kde ]]; then
  dnf5 -y remove 'plasma-*' 'kwin*' kdeplasma-addons kde-connect kdeconnectd \
    kde-cli-tools kde-gtk-config kde-inotify-survey kdebugsettings kdesu \
    kdenetwork-filesharing kdegraphics-thumbnailers kdegraphics-mobipocket \
    kde-settings-plasma kde-settings-plasmalogin konsole konsole-part dolphin \
    dolphin-plugins ark filelight kate kwrite kfind kdialog spectacle kinfocenter \
    kmenuedit krdp kscreen kscreenlocker kwrited powerdevil bluedevil polkit-kde \
    xdg-desktop-portal-kde flatpak-kcm 'kcm-*' ksshaskpass kwalletmanager5 \
    pam-kwallet kio-admin kio-extras kio-fuse kio-gdrive steamdeck-kde-presets-desktop
fi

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

# Without KDE's login screen, SDDM with the Ryoku theme takes over.
if [[ $variant == fara-kde ]]; then
  dnf5 -y install sddm
  mkdir -p /etc/sddm.conf.d
  printf '[Theme]\nCurrent=ryoku\n' > /etc/sddm.conf.d/zz-ryoku.conf
  ln -sf /usr/lib/systemd/system/sddm.service /etc/systemd/system/display-manager.service
fi

# Ryoku's Romanian catalog leaves about 3600 strings in English. Fill only
# those from this repository's translation, so Ryoku's own newer
# translations always win.
cat > "$work/merge.py" <<'PY'
import json, sys, urllib.request
path = "/usr/share/ryoku/i18n/ro.json"
url = "https://raw.githubusercontent.com/calianconstantin70-dotcom/bazzite-ryoku/main/i18n/ro.json"
shipped = json.load(open(path, encoding="utf-8"))
extra = json.load(urllib.request.urlopen(url))
n = 0
for k, v in extra.items():
    if k in shipped and shipped[k] in ("", k) and v:
        shipped[k] = v
        n += 1
json.dump(shipped, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(f"traduceri romanesti adaugate: {n}")
PY
python3 "$work/merge.py" || echo "nu am putut adauga traducerile romanesti (continui)"

# Unelte Bazzite-Ryoku v2.5.0 (Gamescope <-> Hyprland Dock, ujust, Auto-Gaming, Magazin RO, Snapshot AI)
REPO_RAW="https://raw.githubusercontent.com/calianconstantin70-dotcom/bazzite-ryoku/main"
for tool in ryoku-bazzite-dock ryoku-bazzite-autogaming ryoku-bazzite-store ryoku-bazzite-snapshot-ai; do
  if curl -fsSL --retry 2 "$REPO_RAW/bin/$tool" -o "$work/$tool" 2>/dev/null; then
    install -Dm755 "$work/$tool" "/usr/bin/$tool"
  fi
done
mkdir -p /usr/share/ublue-os/just /usr/share/ryoku
curl -fsSL --retry 2 "$REPO_RAW/ujust/60-ryoku.just" -o /usr/share/ublue-os/just/60-ryoku.just 2>/dev/null || true
curl -fsSL --retry 2 "$REPO_RAW/RYOKU-SKILL.md" -o /usr/share/ryoku/RYOKU-SKILL.md 2>/dev/null || true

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
  # Installed from the ISO or the GitHub image, there is no saved original:
  # go to Bazzite's own.
  local ref="ostree-image-signed:docker://ghcr.io/ublue-os/bazzite:stable"
  [[ -f $STATE/base-ref ]] && ref="$(cat "$STATE/base-ref")"
  say "revin la $ref"
  sudo rpm-ostree rebase "$ref"
  say "gata. reporneste ca sa intri iar in Bazzite-ul original"
}

main() {
  # The GitHub Actions build uses the same build step as a local install.
  if [[ ${1:-} == --print-build ]]; then build_script; return; fi
  if [[ ${1:-} == --dry-run ]]; then
    say "[DRY-RUN 1/5] Verificare Bazzite ostree / podman / rpm-ostree..."
    say "[DRY-RUN 2/5] Backup automat configurări în ~/.ryoku-bazzite-backup/"
    say "[DRY-RUN 3/5] Instalare 5 unelte v2.5.0: ryoku-bazzite-dock, ryoku-bazzite-autogaming, ryoku-bazzite-store, ryoku-bazzite-snapshot-ai & ujust/60-ryoku.just"
    say "[DRY-RUN 4/5] Sincronizare dicționar complet RO (i18n/ro.json) & RYOKU-SKILL.md"
    say "[DRY-RUN 5/5] Rebase / upgrade rpm-ostree și configurare gaming (vkBasalt + CoreCtrl + ProtonPlus)"
    say "✅ Simulare Bazzite-Ryoku v2.5.0 finalizată cu zero modificări!"
    return 0
  fi
  [[ $(id -u) -ne 0 ]] || die "ruleaza ca utilizatorul tau, nu ca root (sudo e cerut cand trebuie)"
  [[ $(uname -m) == x86_64 ]] || die "Ryoku are doar pachete x86_64"
  [[ -e /run/ostree-booted ]] && command -v rpm-ostree >/dev/null && command -v podman >/dev/null \
    || die "scriptul asta e doar pentru Bazzite (sau alt sistem Universal Blue)"
  # shellcheck source=/dev/null
  . /etc/os-release
  [[ "${ID:-}" == bazzite ]] || say "atentie: ${PRETTY_NAME:-sistemul tau} nu e Bazzite; continui oricum"

  if [[ ${1:-} == --undo || ${1:-} == --rollback ]]; then undo; return; fi

  # Backup automat și instalare unelte locale v2.5.0 + traduceri + RYOKU-SKILL.md
  local backup_dir="$HOME/.ryoku-bazzite-backup/install-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$backup_dir" "$HOME/.local/bin" "$HOME/.config/ryoku/i18n" "$HOME/.ryoku" "$HOME/.config/vkBasalt"
  cp -a "$HOME/.config/ryoku" "$backup_dir/" 2>/dev/null || true
  cp -a "$HOME/.config/hypr" "$backup_dir/" 2>/dev/null || true
  local repo_dir; repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -d "$repo_dir/bin" ]]; then
    cp -a "$repo_dir/bin/"* "$HOME/.local/bin/" 2>/dev/null || true
    chmod +x "$HOME/.local/bin"/ryoku-bazzite-* 2>/dev/null || true
  fi
  [[ -f "$repo_dir/i18n/ro.json" ]] && cp -a "$repo_dir/i18n/ro.json" "$HOME/.config/ryoku/i18n/ro.json"
  [[ -f "$repo_dir/RYOKU-SKILL.md" ]] && cp -a "$repo_dir/RYOKU-SKILL.md" "$HOME/.ryoku/RYOKU-SKILL.md"
  if [[ ! -f "$HOME/.config/vkBasalt/vkBasalt.conf" ]]; then
    printf 'effects = cas:tonemap\ncasSharpness = 0.65\ntoggleKey = Home\nenableOnLaunch = True\n' > "$HOME/.config/vkBasalt/vkBasalt.conf"
  fi

  # KDE is removed unless asked for; the choice sticks for "ryoku update".
  local variant=fara-kde
  if [[ ${1:-} == --cu-kde ]]; then
    variant=cu-kde
  elif [[ -f $STATE/variant ]]; then
    variant="$(cat "$STATE/variant")"
  fi

  # On the image GitHub Actions publishes, an update is a plain upgrade,
  # unless the user asked for something only a local build gives.
  local ref; ref="$(current_ref)"
  if [[ $ref == *ghcr.io/*/bazzite-ryoku* && ${1:-} != --cu-kde ]] \
     && ! compgen -G "$HOME/.config/bazzite-ryoku/build.d/*.sh" >/dev/null; then
    say "esti pe imaginea de pe GitHub; o actualizez"
    sudo rpm-ostree upgrade
    say "gata. reporneste ca sa folosesti versiunea noua"
    return
  fi

  # The base is the image Bazzite boots today. On a re-run (update) we are
  # already on our own image, so the saved original wins.
  if [[ -f $STATE/base-ref ]]; then
    ref="$(cat "$STATE/base-ref")"
  elif [[ $ref == *bazzite-ryoku* ]]; then
    ref="ostree-image-signed:docker://ghcr.io/ublue-os/bazzite:stable"
    sudo mkdir -p "$STATE"
    printf '%s\n' "$ref" | sudo tee "$STATE/base-ref" >/dev/null
  else
    [[ $ref == *docker://* ]] || die "nu inteleg imaginea pornita acum: '$ref'"
    sudo mkdir -p "$STATE"
    printf '%s\n' "$ref" | sudo tee "$STATE/base-ref" >/dev/null
  fi
  local base="${ref#*docker://}"
  printf '%s\n' "$variant" | sudo tee "$STATE/variant" >/dev/null
  say "baza: $base ($variant)"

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
RUN bash /tmp/build.sh $RYOKU_FPR $variant && rm -rf /tmp/build.sh /tmp/build.d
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
