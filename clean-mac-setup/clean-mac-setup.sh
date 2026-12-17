#!/bin/bash
# Clean Mac setup for OBS machine
# Run: chmod +x clean-mac-setup.sh && ./clean-mac-setup.sh
set -e

# ---------- Choose what to do up front ----------
echo "Choose what to do:"
echo "  1) Homebrew + OBS"
echo "  2) Blackmagic Desktop Video"
echo "  3) OBS profile 'vip-engine' (1080p50 settings)"
echo "  4) AnyDesk (via Homebrew)"
echo "  5) TeamViewer (via Homebrew)"
echo "  6) Mac settings (Dock, hot corners, widgets, click-to-show-desktop, key repeat, sleep, screensaver/lock)"
echo "  7) Power warning (big red banner when not on AC power for 10-20 min)"
read -r -p "Enter numbers separated by spaces (e.g. '1 2 6'), or press Enter for none: " choices
INSTALL_OBS=false; INSTALL_DV=false; INSTALL_OBS_PROFILE=false; INSTALL_ANYDESK=false; INSTALL_TEAMVIEWER=false; APPLY_MAC_SETTINGS=false; INSTALL_POWER_WARNING=false
for c in $choices; do
  case "$c" in
    1) INSTALL_OBS=true ;;
    2) INSTALL_DV=true ;;
    3) INSTALL_OBS_PROFILE=true ;;
    4) INSTALL_ANYDESK=true ;;
    5) INSTALL_TEAMVIEWER=true ;;
    6) APPLY_MAC_SETTINGS=true ;;
    7) INSTALL_POWER_WARNING=true ;;
    *) echo "Ignoring unknown choice: $c" ;;
  esac
done

# ---------- Optional: Mac settings ----------
apply_mac_settings() {
  echo "== Dock: remove all apps (Finder + Trash stay), auto-hide =="
  defaults write com.apple.dock persistent-apps -array
  defaults write com.apple.dock persistent-others -array
  defaults write com.apple.dock show-recents -bool false
  defaults write com.apple.dock autohide -bool true

  echo "== Hot corners: disable all =="
  for c in tl tr bl br; do
    defaults write com.apple.dock "wvous-$c-corner" -int 1
    defaults write com.apple.dock "wvous-$c-modifier" -int 0
  done

  killall Dock

  # Verify: on a fresh Mac the Dock can restore its old layout on restart
  dock_count() { defaults read com.apple.dock persistent-apps 2>/dev/null | grep -c tile-type || true; }
  sleep 3
  if [ "$(dock_count)" -gt 0 ]; then
    echo "Dock not empty yet, trying again..."
    defaults write com.apple.dock persistent-apps -array
    killall Dock
    sleep 3
    if [ "$(dock_count)" -gt 0 ]; then
      echo "WARNING: Dock still has apps. Restart the Mac and run the script again."
    fi
  fi

  echo "== Desktop widgets: hide (Sonoma+) =="
  defaults write com.apple.WindowManager StandardHideWidgets -bool true
  defaults write com.apple.WindowManager StageManagerHideWidgets -bool true

  echo "== Click wallpaper to show desktop: off (Sonoma+) =="
  defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

  echo "== Keyboard: fast key repeat (takes effect after log out/in) =="
  defaults write -g InitialKeyRepeat -int 15   # delay before repeat starts (UI shortest = 15)
  defaults write -g KeyRepeat -int 2           # repeat rate (UI fastest = 2)

  echo "== Power: never sleep on charger (needs sudo) =="
  sudo pmset -c sleep 0 displaysleep 0 disksleep 0

  echo "== Screensaver + lock: off =="
  defaults -currentHost write com.apple.screensaver idleTime -int 0
  sysadminctl -screenLock off -password -   # prompts for your login password
}

if $APPLY_MAC_SETTINGS; then
  apply_mac_settings
fi

# ---------- Optional: power warning ----------
# A LaunchAgent checks the power source every 10 min. On the second check in a row
# that finds the Mac off AC power, a red banner covers the top third of the main
# screen until it is clicked (it comes back at the next check while still unplugged).
# Desktop Macs always report AC power unless a UPS is connected over USB.
PW_LABEL="dk.dr.power-warning"
PW_DIR="$HOME/Library/Application Support/power-warning"
PW_PLIST="$HOME/Library/LaunchAgents/$PW_LABEL.plist"

install_power_warning() (
  mkdir -p "$PW_DIR" "$HOME/Library/LaunchAgents" || exit 1

  cat > "$PW_DIR/check.sh" <<'EOF' || exit 1
#!/bin/bash
DIR="$HOME/Library/Application Support/power-warning"
STATE="$DIR/off-ac-since"
LIMIT=540   # 9 min, so the second 10-min check always warns despite launchd jitter

if pmset -g ps | head -1 | grep -q "'AC Power'"; then
  rm -f "$STATE"
  pkill -f power-warning-window.js
  exit 0
fi

[ -f "$STATE" ] || date +%s > "$STATE"
if (( $(date +%s) - $(cat "$STATE") >= LIMIT )) && ! pgrep -f power-warning-window.js >/dev/null; then
  osascript -l JavaScript "$DIR/power-warning-window.js" >/dev/null 2>&1 &
fi
EOF
  chmod +x "$PW_DIR/check.sh" || exit 1

  cat > "$PW_DIR/power-warning-window.js" <<'EOF' || exit 1
ObjC.import('Cocoa');
const app = $.NSApplication.sharedApplication;
app.setActivationPolicy(1);                       // accessory: no Dock icon

const s = $.NSScreen.mainScreen.frame;            // main screen only, never the OBS projector
const W = s.size.width, h = s.size.height / 3;
const rect = $.NSMakeRect(s.origin.x, s.origin.y + s.size.height - h, W, h);
const w = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer(rect, 0, 2, false);
w.backgroundColor = $.NSColor.systemRedColor;
w.level = 1000;                                   // above full-screen apps
w.collectionBehavior = 1 | 256;                   // all Spaces + over full screen

// Centered label; font shrinks until the text fits within 90% of the screen width
function label(text, size, centerY) {
  const t = $.NSTextField.labelWithString(text);
  t.textColor = $.NSColor.whiteColor;
  do {
    t.font = $.NSFont.boldSystemFontOfSize(size);
    t.sizeToFit;
    size *= 0.95;
  } while (t.frame.size.width > W * 0.9);
  const f = t.frame.size;
  t.frame = $.NSMakeRect((W - f.width) / 2, centerY - f.height / 2, f.width, f.height);
  w.contentView.addSubview(t);
}
label('⚠️  STRØM IKKE TILSLUTTET  ⚠️', h / 4, h * 0.58);
label('Klik for at lukke', h / 12, h * 0.20);

// Invisible button over the whole banner: any click quits
const b = $.NSButton.alloc.initWithFrame($.NSMakeRect(0, 0, W, h));
b.transparent = true;
b.target = app;
b.action = 'terminate:';
w.contentView.addSubview(b);

w.orderFrontRegardless;
app.run;
EOF

  # AbandonProcessGroup: otherwise launchd kills the banner when check.sh exits
  cat > "$PW_PLIST" <<EOF || exit 1
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$PW_LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$PW_DIR/check.sh</string></array>
  <key>StartInterval</key><integer>600</integer>
  <key>RunAtLoad</key><true/>
  <key>AbandonProcessGroup</key><true/>
</dict>
</plist>
EOF
  plutil -lint "$PW_PLIST" >/dev/null || exit 1

  launchctl bootout "gui/$(id -u)/$PW_LABEL" 2>/dev/null || true   # reload if already installed
  launchctl bootstrap "gui/$(id -u)" "$PW_PLIST" || exit 1
)

if $INSTALL_POWER_WARNING; then
  echo "== Power warning =="
  if install_power_warning; then
    echo "Power warning installed (checks every 10 min)."
  else
    echo "WARNING: Power warning not installed."
  fi
fi

# ---------- Optional: Homebrew apps (OBS, AnyDesk, TeamViewer) ----------
ensure_brew() {
  if ! command -v brew >/dev/null; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
}

# brew refuses (and would stop the script) if the app was installed by hand
brew_cask_install() {  # <cask> <App name in /Applications>
  if [ -d "/Applications/$2.app" ]; then
    echo "$2 is already installed, skipping."
  else
    ensure_brew
    brew install --cask "$1"
  fi
}

if $INSTALL_OBS; then
  echo "== OBS =="
  ensure_brew
  brew_cask_install obs OBS
fi
if $INSTALL_ANYDESK; then
  echo "== AnyDesk =="
  brew_cask_install anydesk AnyDesk
fi
if $INSTALL_TEAMVIEWER; then
  echo "== TeamViewer =="
  brew_cask_install teamviewer TeamViewer
fi

# ---------- Optional: OBS profile ----------
# Fetched from GitHub so it also works when the script is run via curl
OBS_PROFILE_URL="https://raw.githubusercontent.com/simonsundgaard/clean-mac-setup-obs/main/clean-mac-setup/obs/vipengine/basic.ini"
OBS_PROFILE_NAME="vip-engine"
OBS_PROFILE_DIR="vipengine"
OBS_CONFIG="$HOME/Library/Application Support/obs-studio"

install_obs_profile() (
  if pgrep -xiq obs; then   # OBS overwrites its config when it quits
    echo "OBS is running. Quit OBS and run the script again." >&2; exit 1
  fi
  dest="$OBS_CONFIG/basic/profiles/$OBS_PROFILE_DIR"
  mkdir -p "$dest" || exit 1
  [ -f "$dest/basic.ini" ] && { cp "$dest/basic.ini" "$dest/basic.ini.bak.$(date +%Y%m%d-%H%M%S)" || exit 1; }

  # Point recording paths at this user's home folder, and drop the
  # browser-dock cookie id, which belongs to the Mac the profile was exported from
  curl -fsSL "$OBS_PROFILE_URL" \
    | sed -E -e "s#^((Rec|FF)?FilePath)=/Users/[^/]+#\1=$HOME#" -e '/^CookieId=/d' \
    > "$dest/basic.ini.new" || exit 1
  grep -q "^Name=$OBS_PROFILE_NAME\$" "$dest/basic.ini.new" || { echo "Downloaded profile looks wrong" >&2; exit 1; }
  mv "$dest/basic.ini.new" "$dest/basic.ini" || exit 1

  # Make it the active profile (user.ini only exists once OBS has been opened)
  user_ini="$OBS_CONFIG/user.ini"
  if [ -f "$user_ini" ] && grep -q '^ProfileDir=' "$user_ini"; then
    cp "$user_ini" "$user_ini.bak" || exit 1
    sed -i '' -e "s#^Profile=.*#Profile=$OBS_PROFILE_NAME#" -e "s#^ProfileDir=.*#ProfileDir=$OBS_PROFILE_DIR#" "$user_ini" || exit 1
  else
    echo "OBS hasn't been opened yet: choose Profile > $OBS_PROFILE_NAME in OBS once."
  fi
)

if $INSTALL_OBS_PROFILE; then
  echo "== OBS profile: $OBS_PROFILE_NAME =="
  if install_obs_profile; then
    echo "OBS profile '$OBS_PROFILE_NAME' installed."
  else
    echo "WARNING: OBS profile not installed. Import it in OBS via Profile > Import."
  fi
fi

# ---------- Optional: Blackmagic Desktop Video ----------
# Download via Blackmagic's (undocumented) download API. Request format adapted from
# https://github.com/pardeyke/homebrew-blackmagic (BSD-2-Clause, (c) Jonas Pardeyke).
# Pinned version. To update, find the "downloadId" of the newest "Desktop Video" Mac entry in
# https://www.blackmagicdesign.com/api/support/us/downloads.json
BMD_DV_VERSION="16.6"
BMD_DV_ID="1d321868eee743d09a8b6191a2c0410e"

# Every command checks its own exit code: set -e is ignored when called from "if"
install_desktop_video() (
  tmp="$(mktemp -d /private/tmp/bmd-dv.XXXXXX)" || exit 1
  trap 'hdiutil detach "$tmp/mnt" -force >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

  url="$(curl -fsS -X POST -H 'Content-Type: application/json' \
    -A 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko)' \
    -d '{"platform":"Mac OS X","policy":true,"country":"us","downloadOnly":true}' \
    "https://www.blackmagicdesign.com/api/register/us/download/$BMD_DV_ID")" || exit 1
  [[ "$url" == https://sw.blackmagicdesign.com/* ]] || { echo "Unexpected download URL: $url" >&2; exit 1; }

  echo "Downloading Desktop Video $BMD_DV_VERSION..."
  curl -fL --progress-bar -o "$tmp/dv.zip" "$url" || exit 1
  ditto -x -k "$tmp/dv.zip" "$tmp/unzipped" || exit 1

  pkg="$(find "$tmp/unzipped" -maxdepth 3 -iname '*.pkg' -print -quit)"
  if [ -z "$pkg" ]; then
    dmg="$(find "$tmp/unzipped" -maxdepth 3 -iname '*.dmg' -print -quit)"
    [ -n "$dmg" ] || { echo "No installer found in download" >&2; exit 1; }
    mkdir "$tmp/mnt" || exit 1
    printf 'Y\n' | hdiutil attach -nobrowse -readonly -mountpoint "$tmp/mnt" "$dmg" >/dev/null || exit 1
    pkg="$(find "$tmp/mnt" -maxdepth 3 -iname '*.pkg' -print -quit)"
    [ -n "$pkg" ] || { echo "No .pkg found inside $dmg" >&2; exit 1; }
  fi

  # Refuse anything not signed by Blackmagic and accepted by Gatekeeper
  pkgutil --check-signature "$pkg" | grep -q "Developer ID Installer: Blackmagic Design" \
    || { echo "Installer is not signed by Blackmagic Design, refusing to install" >&2; exit 1; }
  spctl --assess --type install "$pkg" \
    || { echo "Gatekeeper rejected the installer, refusing to install" >&2; exit 1; }

  sudo installer -pkg "$pkg" -target /
)

if $INSTALL_DV; then
  echo "== Blackmagic Desktop Video $BMD_DV_VERSION =="
  if install_desktop_video; then
    echo "Desktop Video installed. Approve the Blackmagic extension in"
    echo "System Settings > Privacy & Security, then restart."
  else
    echo "WARNING: Desktop Video install failed. Download it manually from"
    echo "https://www.blackmagicdesign.com/support/family/capture-and-playback"
  fi
fi

echo "Done. Log out/in or reboot to be sure everything applied."
