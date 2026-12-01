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

At the start you pick what to run: Homebrew + OBS, Blackmagic Desktop Video, the OBS profile in `obs/`, AnyDesk, TeamViewer and the Mac settings (Dock, hot corners, widgets, sleep, screensaver/lock), e.g. `1 2 3 4 5 6` for all. To only update Desktop Video on a Mac that is already set up, enter `2`. You may be asked for your password (sudo and screen-lock settings). Log out/in or reboot afterwards.
