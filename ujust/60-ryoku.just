# Rețete ujust Ryoku pentru Bazzite (rpm-ostree immutable)

ryoku-update:
    rpm-ostree upgrade && flatpak update -y

ryoku-gaming:
    bash -lc 'export ENABLE_VKBASALT=1 MANGOHUD=1 RADV_PERFTEST=aco; notify-send "Ryoku Gaming Bazzite" "vkBasalt + MangoHud activate!"'

ryoku-repara:
    bash -lc 'mkdir -p ~/.ryoku-bazzite-backup && cp -a ~/.config/ryoku/i18n ~/.ryoku-bazzite-backup/ 2>/dev/null || true; rpm-ostree status'

ryoku-rollback:
    rpm-ostree rollback
