# clean-mac-setup

Run directly from GitHub (copy/paste into Terminal):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/simonsundgaard/clean-mac-setup-obs/main/clean-mac-setup/clean-mac-setup.sh)
```

Or run from a local clone, in this folder:

```bash
chmod +x clean-mac-setup.sh
./clean-mac-setup.sh
```

At the start you pick what to run: Homebrew + OBS, Blackmagic Desktop Video, the OBS profile in `obs/`, AnyDesk, TeamViewer, the Mac settings (Dock, hot corners, widgets, click-to-show-desktop, key repeat, sleep, screensaver/lock) and the power warning, e.g. `1 2 3 4 5 6 7` for all. To only update Desktop Video on a Mac that is already set up, enter `2`. You may be asked for your password (sudo and screen-lock settings). Log out/in or reboot afterwards.

The power warning checks the power source every 10 minutes. If the Mac has been off AC power for two checks in a row (10–20 minutes), a red "STRØM IKKE TILSLUTTET" banner covers the top third of the main screen. Click it to close it; it comes back every 10 minutes until power is reconnected. It only works on MacBooks, or on desktop Macs with a UPS connected over USB. To remove it:

```bash
launchctl bootout gui/$(id -u)/dk.dr.power-warning
rm ~/Library/LaunchAgents/dk.dr.power-warning.plist
rm -r ~/Library/Application\ Support/power-warning
```
