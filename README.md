# Service Toggle

A KDE Plasma 6 panel widget for monitoring and toggling systemd services from the system tray.

## Features

- Single tray icon with a popup listing all configured services
- Toggle services on/off with a switch
- Optional link button per service to open its web interface
- State auto-refreshes every 5 seconds via D-Bus

## Requirements

- KDE Plasma 6
- systemd

## Installation

### Via kpackagetool (recommended)

```bash
git clone https://github.com/lrbrwnn1/com.rex.servicetoggle
kpackagetool6 --type Plasma/Applet --install com.rex.servicetoggle
```

### Manual

```bash
cp -r com.rex.servicetoggle ~/.local/share/plasma/plasmoids/
kquitapp6 plasmashell && kstart plasmashell
```

Then right-click the panel → Add Widgets → search for **Service Toggle**.

## Configuration

Open the widget settings and click **Add Service…** to browse every installed
system and user service. Search by name or description, filter by scope, and
click a service to add it with its name, unit and scope filled in.

Two filters are on by default:

- **Hide OS services** hides core system and desktop-session plumbing
  (`systemd-*`, dbus, NetworkManager, pipewire, …). The name patterns are in
  `osPatterns` in `contents/ui/ConfigPage.qml`.
- **Hide helper units** hides static, alias, generated and masked units. Units
  you wrote yourself (under `/etc/systemd` or `~/.config/systemd`) are always shown.

Use **Enter Manually…** to type a unit that isn't listed. Each entry takes:

| Field | Required | Description |
|-------|----------|-------------|
| Name  | Yes | Display label |
| Unit  | Yes | systemd unit name, e.g. `nginx.service` |
| Icon  | No  | KDE icon name, e.g. `server-database` |
| URL   | No  | Web interface URL — adds a link button in the popup |
| Scope | No  | Tick "User service" for units run by `systemctl --user` (no polkit prompt) |

## Permissions

Controlling system services requires polkit authorisation. Your user will be prompted the first time, or you can grant persistent access via a polkit rule.

## License

GPL-2.0-or-later — see [GNU GPL v2](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html).
