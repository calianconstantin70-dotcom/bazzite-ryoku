# Ryoku pe Bazzite

Pune desktopul Ryoku (Hyprland) peste Bazzite, ca să ai Hyprland-ul de la Ryoku împreună cu tot ce are Bazzite pentru gaming.

**Ryoku nu suportă oficial Bazzite.** Scriptul ăsta e neoficial. Fă backup înainte.

## Cum funcționează

Bazzite e un sistem imutabil: partea de bază e doar pentru citire, de aceea installerul oficial Ryoku refuză să ruleze pe el. Scriptul nu modifică sistemul pornit. Construiește pe calculatorul tău o imagine nouă de sistem, „Bazzite + pachetele Fedora ale Ryoku”, și trece sistemul pe ea. Imaginea veche rămâne în meniul de boot.

## Instalare

Pune folderul pe GitHub și rulează:

```bash
curl -fsSL https://raw.githubusercontent.com/calianconstantin70-dotcom/bazzite-ryoku/main/install.sh | bash
```

Sau, cu folderul copiat local:

```bash
bash install.sh
```

Construcția imaginii durează 10-30 de minute și descarcă cam 1 GB. La final repornește și alege sesiunea **Hyprland** la ecranul de login. La prima intrare, Ryoku își pune singur configurația.

## Ce schimbă față de Bazzite

- Se adaugă Ryoku, Hyprland și un mic pachet `bazzite-ryoku-compat`. Pachetul le spune lui Hyprland și Ryoku că Xwayland-ul din Terra și driverul Logitech din Bazzite le îndeplinesc cerințele, așa că nu trebuie înlocuite.
- **Firefox** rămâne cel din Flatpak, care vine cu Bazzite.
- Kernelul, driverele (inclusiv volanele Logitech), Xwayland-ul din Terra, Steam, ecranul de login și restul Bazzite-ului rămân neschimbate.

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
