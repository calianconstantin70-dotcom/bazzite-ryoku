# Ryoku pe Bazzite (`v2.5.0`)

Pune desktopul **Ryoku (Hyprland + 100% Limba Română + OmaTools)** peste **Bazzite (`rpm-ostree` / `ujust` / `Gamescope`)**, ca să ai Hyprland-ul, barele Quickshell și uneltele tale împreună cu tot ce are Bazzite pentru gaming.

**Ryoku nu suportă oficial Bazzite.** Scriptul ăsta face backup automat în `~/.ryoku-bazzite-backup/` și păstrează imaginea anterioară în `rpm-ostree` pentru revenire sigură.

## Noutăți Exclusive Release `v2.5.0`
1. **`ryoku-bazzite-dock` (Gamescope ↔ Hyprland):** Comutare instantanee între sesiunea Steam Big Picture (**Gamescope**) și desktop-ul **Ryoku Hyprland**.
2. **Rețete integrate `ujust ryoku-*` (`ujust/60-ryoku.just`):** `ujust ryoku-update`, `ujust ryoku-gaming`, `ujust ryoku-repara` și `ujust ryoku-rollback` instalate în `/usr/share/ublue-os/just/`.
3. **`ryoku-bazzite-autogaming`:** Detectare automată jocuri Steam / Lutris / Heroic → activare automată `vkBasalt` + `MangoHud` + oprire animații Hyprland în meci.
4. **`ryoku-bazzite-store`:** Manager interactiv `fzf` în limba română pentru **Flathub (Flatpak)**, **`rpm-ostree`**, **Homebrew** și revenire `rollback` fără erori de sistem read-only.
5. **`ryoku-bazzite-snapshot-ai` + `RYOKU-SKILL.md`:** Snapshot complet de siguranță + ghid maleabil pentru agenții AI (`Antigravity`, `Amp`, `Ryoni`, `Ollama`) sincronizat cu întreaga traducere românească (`18.700+` chei în [`i18n/ro.json`](i18n/ro.json)).

## Cum funcționează

Bazzite e un sistem imutabil: partea de bază e doar pentru citire, de aceea installerul oficial Ryoku refuză să ruleze pe el. Scriptul nu modifică sistemul pornit. Construiește pe calculatorul tău o imagine nouă de sistem, „Bazzite + pachetele Fedora ale Ryoku”, și trece sistemul pe ea. Imaginea veche rămâne în meniul de boot.

## Instalare

Ai trei variante.

**1. Din ISO (calculator gol).** Descarcă ISO-ul din pagina [Actions → Construiește ISO](https://github.com/calianconstantin70-dotcom/bazzite-ryoku/actions/workflows/iso.yml): deschide ultima rulare reușită și descarcă artefactul `bazzite-ryoku-iso`. Scrie-l pe un stick cu balenaEtcher și pornește iMac-ul ținând tasta Option. La instalare alege limba **Română**.

**2. Pe un Bazzite deja instalat, cu imaginea gata făcută** (fără așteptare, se actualizează singură):

```bash
sudo rpm-ostree rebase ostree-unverified-registry:ghcr.io/calianconstantin70-dotcom/bazzite-ryoku:latest
```

**3. Pe un Bazzite deja instalat, construită pe calculatorul tău** (dacă vrei scripturi proprii în `build.d` sau KDE de rezervă):

```bash
curl -fsSL https://raw.githubusercontent.com/calianconstantin70-dotcom/bazzite-ryoku/main/install.sh | bash
```

Cu `bash -s -- --cu-kde` la final păstrezi KDE ca desktop de rezervă. Construcția durează 10-30 de minute și descarcă cam 1 GB.

După repornire, Ryoku apare direct la login. La prima intrare își pune singur configurația.

## Ce schimbă față de Bazzite

- **KDE Plasma e scos** (96 de pachete, toate KDE: desktopul, ecranul de login și aplicațiile KDE). Login-ul e SDDM cu tema Ryoku. Steam, actualizările și uneltele Bazzite rămân.
- Se adaugă Ryoku, Hyprland și un mic pachet `bazzite-ryoku-compat`. Pachetul le spune lui Hyprland și Ryoku că Xwayland-ul din Terra și driverul Logitech din Bazzite le îndeplinesc cerințele, așa că nu trebuie înlocuite.
- **Traducerea română a Ryoku e completată**: Ryoku vine cu aproximativ 3600 de texte netraduse în română, iar imaginea adaugă 3162 de traduceri din [`i18n/ro.json`](i18n/ro.json). Restul sunt nume de produse, comenzi sau cuvinte identice în română. Dacă Ryoku traduce el un text într-o versiune nouă, traducerea lui are prioritate.
- **Firefox** rămâne cel din Flatpak, care vine cu Bazzite.
- Kernelul, driverele (inclusiv volanele Logitech), Xwayland-ul din Terra, Steam și restul Bazzite-ului rămân neschimbate.

## Gaming

Tot ce are Bazzite pentru jocuri rămâne: Steam, Lutris, gamescope, MangoHud, vkBasalt, umu-launcher, driverele Mesa și kernelul Bazzite. Scriptul mai adaugă:

- **GameMode**, inclusiv versiunea pe 32 de biți pentru jocurile vechi.
- **winetricks și protontricks**, care repară jocurile Windows care nu pornesc.
- **ProtonPlus**, din care instalezi Proton-GE în Steam.

Ryoku are și el un **Gaming mode**, care oprește animațiile și blur-ul desktopului. Jocurile din Steam primesc oricum automat ecran fără efecte și latență mică.

Cel mai mult FPS câștigi dacă joci la 1080p și lași gamescope să mărească imaginea cu FSR. Pui asta în Steam, la Properties → Launch Options:

```
gamescope -w 1920 -h 1080 -W 3840 -H 2160 -F fsr -f -- %command%
```

## Panoul de control AMD

Scriptul instalează **CoreCtrl**, cel mai apropiat program de panoul AMD de pe Windows (Adrenalin), și deblochează overclock-ul plăcii (`amdgpu.ppfeaturemask=0xffffffff`). Funcțiile din Adrenalin au pe Linux următoarele echivalente:

| Pe Windows (Adrenalin) | Aici |
|---|---|
| Overclock, undervolt, limită de putere | CoreCtrl |
| Profile pe fiecare joc | CoreCtrl (profile automate pe aplicație) |
| Monitorizare GPU, FPS pe ecran | MangoHud, CoreCtrl |
| Radeon Chill (limită de FPS) | MangoHud `fps_limit` sau `gamescope -r 60` |
| RSR / FSR (mărire imagine) | `gamescope -F fsr` |
| Radeon Image Sharpening | vkBasalt (CAS) |
| ReLive (înregistrare) | GPU Screen Recorder, inclus în Ryoku |
| Actualizare driver | vine automat cu actualizarea Bazzite |

**Ventilatoarele iMac-ului** sunt controlate de Mac, nu de placa video, așa că CoreCtrl nu le poate regla. **FreeSync nu există** pe ecranul iMac-ului. Overclock-ul pe un iMac încălzește mult, așa că fă-l în pași mici.

## Ecranul 5K

Pe iMac 19,1, Linux arată acum **3840×2160 (4K)**, nu 5120×2880. Ecranul 5K e de fapt două jumătăți legate prin două cabluri interne, iar kernelul Linux încă nu știe să o pornească pe a doua. Patch-urile care repară asta sunt în curs de acceptare la AMD (noiembrie 2026). Când ajung în kernel, Bazzite le primește singur la update.

Până atunci, 4K cu scalare 1.5 arată aproape la fel ca 5K cu scalare 2: ambele dau un desktop de mărimea 2560×1440.

## Modificările tale (Antigravity sau de mână)

Ca să nu se piardă nimic la `ryoku update`, la rularea scriptului sau la o versiune nouă de Ryoku, pune modificările în aceste locuri:

| Ce modifici | Unde pui |
|---|---|
| Traduceri Ryoku (română sau altă limbă) | `~/.config/ryoku/i18n/ro.json` (sau `<cod-limbă>.json`), de forma `{"Settings": "Setări"}`. Câștigă peste traducerea inclusă. |
| Fișiere de configurare Ryoku | `~/.config/ryoku/user_edits/`, aceeași structură ca `~/.config`. Câștigă peste update-uri. |
| Setări Hyprland | `~/.config/hypr/user.lua`, nu e atins niciodată. |
| Schimbări de sistem (pachete, fișiere în `/usr`) | un script `.sh` în `~/.config/bazzite-ryoku/build.d/`. Rulează la fiecare instalare și update. |

Limba română e deja inclusă în Ryoku. O alegi din Ryoku Settings.

Spune-i lui Antigravity să ruleze `ryoku owner <fișier>` înainte să modifice ceva. Comanda îi spune unde trebuie pusă modificarea ca să nu fie suprascrisă.

## Actualizare

Scrii `ryoku update` în terminal, sau rulezi din nou același script. Imaginea se reconstruiește din cel mai nou Bazzite, cel mai nou Ryoku și cel mai nou script de pe GitHub, iar scripturile tale din `build.d` se aplică din nou. Folderul tău personal nu e atins.

## Revenire la Bazzite-ul original

```bash
bash install.sh --undo
```

Dacă sistemul nu mai pornește, alege intrarea anterioară din meniul de boot, apoi rulează `--undo`.
