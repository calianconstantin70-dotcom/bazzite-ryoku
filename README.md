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

Pe un ecran 5K, cel mai mult FPS câștigi dacă joci la 1080p și lași gamescope să mărească imaginea cu FSR. Pui asta în Steam, la Properties → Launch Options:

```
gamescope -w 1920 -h 1080 -W 5120 -H 2880 -F fsr -f -- %command%
```

## Actualizare

Rulezi din nou același script. Reconstruiește imaginea din cel mai nou Bazzite și cel mai nou Ryoku. `ryoku update` nu merge aici, pentru că folosește dnf.

## Revenire la Bazzite-ul original

```bash
bash install.sh --undo
```

Dacă sistemul nu mai pornește, alege intrarea anterioară din meniul de boot, apoi rulează `--undo`.
