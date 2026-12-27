# Lumen

A desktop shell for Hyprland on Arch Linux, made with Quickshell. One island at the top of the screen holds the clock, workspaces, notifications, quick settings, app launcher, themes and wallpapers.

It works on Omarchy 4, where it takes the place of Omarchy's shell, and on plain Arch, including Macs with Asahi. MacBooks with a camera notch get an island that goes around it.

## Install

```
curl -fLO https://github.com/Infernalkingjr/lumen/releases/latest/download/install-lumen.sh
bash install-lumen.sh
```

On plain Arch this also sets up Hyprland and a login screen. It says what it will do before it starts.

## Update

Studio → Settings → System → Update. Or:

```
curl -fLO https://github.com/Infernalkingjr/lumen/releases/latest/download/update-lumen.sh
bash update-lumen.sh
```

Your theme, wallpapers, widgets and settings stay. If the new version doesn't start, the old one comes back.

## Remove

```
bash install-lumen.sh --undo
```

## Keys

| Key | What |
|---|---|
| Super+Space | Apps |
| Super+Ctrl+A | Control centre |
| Super+Ctrl+T | Themes |
| Super+Ctrl+W | Wallpapers |
| Super+Escape | Power menu |
| Super+K | Every shortcut |

This repository is made from the project it's developed in, one commit per version.
