###### _<div align="right"><a id="top"></a><sub>// Lumen</sub></div>_

![Lumen](assets/banner.webp)

<div align="center">

[![Version](https://img.shields.io/github/v/release/Infernalkingjr/lumen?style=for-the-badge&label=version&labelColor=1a1b26&color=7aa2f7)](https://github.com/Infernalkingjr/lumen/releases/latest)
![Arch Linux](https://img.shields.io/badge/arch_linux-1a1b26?style=for-the-badge&logo=archlinux&logoColor=7aa2f7)
![Hyprland](https://img.shields.io/badge/hyprland-1a1b26?style=for-the-badge&logo=hyprland&logoColor=7dcfff)
![Quickshell](https://img.shields.io/badge/quickshell-1a1b26?style=for-the-badge&logo=qt&logoColor=9ece6a)

<br>

<a href="#installation"><kbd> <br> Installation <br> </kbd></a>&ensp;&ensp;
<a href="#updating"><kbd> <br> Updating <br> </kbd></a>&ensp;&ensp;
<a href="#login-screen"><kbd> <br> Login screen <br> </kbd></a>&ensp;&ensp;
<a href="#themes"><kbd> <br> Themes <br> </kbd></a>&ensp;&ensp;
<a href="#styles"><kbd> <br> Styles <br> </kbd></a>&ensp;&ensp;
<a href="#files"><kbd> <br> Files <br> </kbd></a>&ensp;&ensp;
<a href="#keybindings"><kbd> <br> Keybindings <br> </kbd></a>&ensp;&ensp;
<a href="#removing"><kbd> <br> Removing <br> </kbd></a>

</div><br>

One island at the top of the screen holds the clock, workspaces, notifications, quick settings, app launcher, themes and wallpapers. It grows into whatever you open and shrinks back when you're done.

<div align="center"><img src="assets/island.gif" width="800" alt="The island opening the control centre, launcher, themes and power menu"/></div>

<br>

<a id="installation"></a>
<img src="assets/head-installation.svg" width="450" alt="Installation"/>

---

Lumen runs on [Arch Linux](https://archlinux.org), also on a Mac with [Asahi](https://asahi-alarm.org), and on [Omarchy](https://omarchy.org) 4.

| On | What the installer does |
|---|---|
| **Omarchy** | Puts Lumen in place of Omarchy's bar, menus, notifications and lock screen. Updates, apps and your own settings stay Omarchy's, and its login screen unless you ask for Lumen's. |
| **Arch** | Sets up Hyprland, Lumen and a login screen next to the desktop you have. |

```shell
curl -fLO https://github.com/Infernalkingjr/lumen/releases/latest/download/install-lumen.sh
bash install-lumen.sh
```

> [!NOTE]
> It says what it's going to do and asks before it starts. It keeps a copy of the settings it replaces.

> [!IMPORTANT]
> On plain Arch it also updates your system and changes your login screen. Plug in the charger, it takes a while.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="updating"></a>
<img src="assets/head-updating.svg" width="450" alt="Updating"/>

---

Open **Studio → Settings → System** and press **Update**. Lumen looks for a new version once a day and installs nothing until you do. After an update it shows what's new.

If your version has no Update button yet:

```shell
curl -fLO https://github.com/Infernalkingjr/lumen/releases/latest/download/update-lumen.sh
bash update-lumen.sh
```

> [!TIP]
> Your theme, wallpapers, widgets and settings stay. If the new version doesn't start, the old one comes back by itself.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="login-screen"></a>
<img src="assets/head-login-screen.svg" width="450" alt="Login screen"/>

---

A login screen for SDDM that uses your Lumen wallpaper and colours. The look comes from [Pixie SDDM](https://github.com/xCaptaiN09/pixie-sddm).

<div align="center"><table><tr><td><img src="assets/login-clock.webp" alt="The clock"/></td><td><img src="assets/login-card.webp" alt="The password card"/></td></tr></table></div>

Press **Install** in the What's new popup, or in **Studio → Settings → System**. Or from a terminal:

```shell
curl -fLO https://github.com/Infernalkingjr/lumen/releases/download/login/install-login.sh
bash install-login.sh
```

It asks for a picture of you, or takes one with `--picture FILE`. Run it again (**Match my wallpaper** in Settings) after changing your wallpaper or theme, because a login screen can't look into your home folder.

> [!CAUTION]
> If the login screen ever stays black, press <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>F3</kbd>, log in there, and run `bash ~/.config/lumen/install-login.sh --undo`. The one from before comes back.

**Omarchy 4.6 and newer** has another login screen, without SDDM. There Lumen's comes with the main installer, which asks for it, and stays through Omarchy's updates:

```shell
bash install-lumen.sh --login      # again after changing your wallpaper or theme
bash install-lumen.sh --no-login   # Omarchy's own back
```

If Lumen's doesn't start, crashes or freezes, Omarchy's own comes up in its place.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="themes"></a>
<img src="assets/head-themes.svg" width="450" alt="Themes"/>

---

A theme colours the island, window borders, terminal, lock screen, mouse cursor, Chromium and GTK apps at once. **Material You** makes one out of your wallpaper, light or dark.

<div align="center">
  <table><tr><td align="center">

[![Catppuccin Latte](assets/chip-catppuccin-latte.svg)](themes/catppuccin-latte.json)
[![Catppuccin Mocha](assets/chip-catppuccin-mocha.svg)](themes/catppuccin-mocha.json)
[![Everforest](assets/chip-everforest.svg)](themes/everforest.json)
[![Gruvbox](assets/chip-gruvbox.svg)](themes/gruvbox.json)
[![Kanagawa](assets/chip-kanagawa.svg)](themes/kanagawa.json)
[![Mono](assets/chip-mono.svg)](themes/mono.json)
[![Nord](assets/chip-nord.svg)](themes/nord.json)
[![Rosé Pine](assets/chip-rose-pine.svg)](themes/rose-pine.json)
[![Tokyo Night](assets/chip-tokyo-night.svg)](themes/tokyo-night.json)

  </td></tr></table>
</div>

<div align="center"><table>
<tr><td align="center">Tokyo Night</td><td align="center">Catppuccin Mocha</td></tr>
<tr><td><img src="assets/theme-tokyo-night.webp"/></td><td><img src="assets/theme-catppuccin-mocha.webp"/></td></tr>
<tr><td align="center">Gruvbox</td><td align="center">Nord</td></tr>
<tr><td><img src="assets/theme-gruvbox.webp"/></td><td><img src="assets/theme-nord.webp"/></td></tr>
<tr><td align="center">Rosé Pine</td><td align="center">Everforest</td></tr>
<tr><td><img src="assets/theme-rose-pine.webp"/></td><td><img src="assets/theme-everforest.webp"/></td></tr>
</table></div>

**Make your own:** in **Studio → Themes**, pick the colours and watch the whole island change with them. Yours can be sent to a friend as a file, and they press **Add a friend's** after copying it.

<div align="center"><img src="assets/maker.webp" width="800" alt="The theme maker"/></div>

> [!TIP]
> **Settings → Look → Light and dark by time** switches between a day theme and a night theme by itself.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="styles"></a>
<img src="assets/head-styles.svg" width="450" alt="Styles"/>

---

<div align="center"><table>
<tr><td align="center">Theme select</td><td align="center">Wallpaper select</td></tr>
<tr><td><img src="assets/themes.webp"/></td><td><img src="assets/walls.webp"/></td></tr>
<tr><td align="center">Widgets, in five looks</td><td align="center">Settings</td></tr>
<tr><td><img src="assets/widgets.webp"/></td><td><img src="assets/settings.webp"/></td></tr>
<tr><td align="center">Launcher</td><td align="center">Emoji</td></tr>
<tr><td><img src="assets/launcher.webp"/></td><td><img src="assets/emoji.webp"/></td></tr>
<tr><td align="center">Focus timer</td><td align="center">Lock screen</td></tr>
<tr><td><img src="assets/focus.webp"/></td><td><img src="assets/lock.webp"/></td></tr>
<tr><td align="center">Power menu</td><td align="center">Notifications</td></tr>
<tr><td><img src="assets/power.webp"/></td><td><img src="assets/notif.webp"/></td></tr>
</table></div>

**Change the look:** Lumen starts in the Original style. **Studio → Settings → Style** has six more, and every part can be changed: top or bottom, floating or attached, corners, height and fonts, pixel ones too.

**Build your own bar:** **Settings → Island** has a picture of the island. Drag the pieces where you want them, or out to take them off: network speed, the mouse's battery, the song, the weather and more. Save it in a scene to share it.

<div align="center"><img src="assets/looks.webp" width="620" alt="The seven styles"/></div>

**Also in Studio → Settings:** a dock, low power mode and natural scrolling. The other styles add pages for Wi-Fi, Bluetooth and sound, and a bigger music card with lyrics. Lyrics come from [lrclib.net](https://lrclib.net), which gets the song and artist name when you open them.

**Ask for it:** press <kbd>Super</kbd> + <kbd>.</kbd> and type what you want, like "dark and cozy" or "wifi off". Simple things need no AI. The rest uses [Claude Code](https://claude.com/claude-code) or [OpenCode](https://opencode.ai) with your own account. It picks from a fixed list of actions, can't delete anything, and one Undo takes it all back.

**Scenes** keep your whole desktop: theme, wallpaper, widgets, style and open apps. Save one for school and one for games, and switch with <kbd>Super</kbd> + <kbd>Z</kbd>.

**Nine come with it:** Moonrise, Campfire, Koi Pond, Orbit, Ink Wash, Overworld, Blueprint, Rainy Window and Phosphor. Each has its own colours, moving wallpaper, fonts and widgets. Your windows stay where they are, and your own desktop is kept, so you can always go back.

<div align="center"><img src="assets/scenes.webp" width="820" alt="Scenes that come with Lumen"/></div>

**Lumen Settings** is in the launcher. It has Lumen's settings and the computer's: screens, keyboard, mouse, power and default apps.

**Alt+Tab with live pictures** and **drawing on screenshots** are switches in **Settings → Desktop**.

**The action button** is one key that does what you pick: an app, a scene, a screenshot, mute, the focus timer or your own command. A tap and a hold can do different things. Set it up in **Settings → Action button**.

**The forum is built in.** [Lumen Forum](https://lumen-forum.pages.dev) is a small place for people who use Lumen, by invite only. Press <kbd>Super</kbd> + <kbd>Y</kbd> and connect once in the browser. After that your messages and threads open in the island or in a window, new messages show up as cards, and the forum takes your colours, corners and fonts. Only you see that. It gets the colours of your theme and four from your wallpaper. The wallpaper itself is only sent if you turn that on in Settings, and nothing is sent before you connect.

**Two more apps** come with it, **Pigeon** for Gmail, your calendar, to-do and news, and **hum**, a music player with lyrics, playlists and mixes. The installer asks about them, and an update puts them in by itself. Remove one with `lumen-more remove pigeon` or `hum` and it stays gone.

**Hide a window** and it keeps running, like a music player. Drop files on the island to carry them to another workspace.

Type `focus 25` in the launcher to start the focus timer. It counts down in the island, and notifications wait until it's over.

Wallpapers can be pictures, GIFs, videos or live ones that are drawn as you watch. Four live ones come with it: aurora, nebula, lava and sunset.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="files"></a>
<img src="assets/head-files.svg" width="450" alt="Files"/>

---

**Lumen Files** is a file manager with two sides, and <kbd>Ctrl</kbd> + <kbd>M</kbd> goes between them. It's in the app launcher.

**Flow** is for getting things done. A folder opens like a door, and the ones you came through stay on the left as spines. Right-click for a wheel of actions. The Pocket at the bottom carries files from one folder to another.

<div align="center"><img src="assets/files.webp" width="800" alt="Folders with a fan of what's in them"/></div><br>

**Map** shows all your folders at once. Zoom in until you're looking at the file itself, or go back in time to see what you worked on that day.

<div align="center"><table><tr><td><img src="assets/files-wheel.webp" alt="The wheel of actions and the Pocket"/></td><td><img src="assets/files-map.webp" alt="All folders on one map"/></td></tr></table></div>

| Keys | |
|---|---|
| Just type | Narrow down the folder |
| <kbd>Space</kbd> | Look at a file |
| <kbd>Ctrl</kbd> + <kbd>X</kbd> / <kbd>C</kbd>, then <kbd>V</kbd> | Move or copy with the Pocket |
| <kbd>F2</kbd> / <kbd>Delete</kbd> | Rename / to the Trash |
| <kbd>Ctrl</kbd> + <kbd>Z</kbd> | Undo |
| <kbd>Ctrl</kbd> + <kbd>F</kbd> | Find anything |
| <kbd>Tab</kbd> | Ask an AI about your files |
| <kbd>Ctrl</kbd> + <kbd>Enter</kbd> | Open the AI in a terminal, in that folder |

It never writes over a file without asking, and it only deletes to the Trash.

> [!NOTE]
> Asking needs [Claude Code](https://claude.com/claude-code) or [OpenCode](https://opencode.ai), signed in with your own account. The AI can look but not change anything. What it reads goes to the company behind it. Hidden files and anything named like a password or key are left out. To leave out more folders, put them in `~/.config/lumen/map-private`, one on each line.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="macbooks"></a>
<img src="assets/head-macbooks.svg" width="450" alt="MacBooks"/>

---

On a MacBook with a camera notch, the island goes around it and everything it opens starts below.

<div align="center"><img src="assets/notch.webp" width="800" alt="The island on both sides of a camera notch"/><br><sub>The notch is drawn in, a screenshot doesn't have one.</sub></div>

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="keybindings"></a>
<img src="assets/head-keybindings.svg" width="450" alt="Keybindings"/>

---

<div align="center">

| Keys | What |
|:---|:---|
| <kbd>Super</kbd> + <kbd>Space</kbd> | Apps |
| <kbd>Super</kbd> + <kbd>E</kbd> | Every workspace |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>A</kbd> | Control centre |
| <kbd>Super</kbd> + <kbd>.</kbd> | Ask |
| <kbd>Super</kbd> + <kbd>Z</kbd> | Scenes |
| <kbd>Super</kbd> + <kbd>Y</kbd> | Forum and chat |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>T</kbd> | Themes |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> | Wallpapers |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>E</kbd> | Emoji |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>Space</kbd> | Hide or show the island |
| <kbd>Super</kbd> + <kbd>M</kbd> | Hide this window |
| <kbd>Super</kbd> + <kbd>Alt</kbd> + <kbd>M</kbd> | Bring back a hidden window |
| <kbd>Super</kbd> + <kbd>Escape</kbd> | Power menu |
| <kbd>Super</kbd> + <kbd>K</kbd> | Every shortcut |

</div>

On a Mac, <kbd>Super</kbd> is the Command key.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="removing"></a>
<img src="assets/head-removing.svg" width="450" alt="Removing"/>

---

```shell
bash install-lumen.sh --undo
```

Your old desktop settings come back. The programs it installed stay, they do no harm.

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>

<a id="credits"></a>
<img src="assets/head-credits.svg" width="450" alt="Credits"/>

---

- [Quickshell](https://quickshell.org) and [Hyprland](https://hypr.land), which it's built on
- [Pixie SDDM](https://github.com/xCaptaiN09/pixie-sddm) by xCaptaiN09 (MIT), for the look of the login screen
- [HyDE](https://github.com/HyDE-Project/HyDE), for the layout of this page
- [Moonrise over Sitka](https://commons.wikimedia.org/wiki/File:Landscape_(20101219-FS-Tongass-SB-001).jpg) by the US Forest Service (public domain), for the Moonrise scene
- [Denali before sunrise](https://commons.wikimedia.org/wiki/File:Denali,_seen_from_Wonder_Lake,_around_2-30_am._(2701cb23-1071-4701-a4b6-09ffe990e291).jpg) and [Denali in the evening light](https://commons.wikimedia.org/wiki/File:Denali,_Denali_National_Park_and_Preserve.jpg) by the US National Park Service (public domain), for Zen
- [Google Sans Flex](https://github.com/googlefonts/googlesans-flex) (OFL), [Inter](https://rsms.me/inter/) (OFL) and [Lucide](https://lucide.dev) (ISC)

<div align="right"><br><a href="#top"><kbd> <br> 🡅 <br> </kbd></a></div>
