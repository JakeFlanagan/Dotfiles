# Dotfiles

> Personal dotfiles for cross-machine continuity. Configs, tooling, and shell preferences: everything needed to make any new box feel like home.

---

## Install

Each section is independent. Run only the ones you want, in any order.

| Section | What it does | Install |
|---|---|---|
| **OMZ** | Zsh, Oh My Zsh, Powerlevel10k, plugins | `bash <(curl -fsSL https://raw.githubusercontent.com/JakeFlanagan/Dotfiles/main/OMZ/install.sh)` |
| **Keyd** | Logitech G502 button remapping via keyd | `bash <(curl -fsSL https://raw.githubusercontent.com/JakeFlanagan/Dotfiles/main/Keyd/install.sh)` |

Installers are idempotent and back up anything they overwrite. See the README in each folder for details and options.

---

## Structure

```
dotfiles/
├── Binaries/   # Standalone scripts and helpers
├── Keyd/       # Input remapping, G502 buttons to numpad, via keyd
├── OMZ/        # Zsh, Oh My Zsh, Powerlevel10k, plugins, custom scripts
└── Scripts/    # Odds and ends: Pi case power button, MKV tool, Proton Mail clean-up
```

Sections are added as needed, each in its own folder. The [Scripts](Scripts/) are separate little tools that you run by hand.

---

## License

Copyright (C) 2026 Jake Flanagan

Licensed under the GNU General Public License v3.0 (GPLv3). See
[`LICENSE`](LICENSE) for the full text. Anyone redistributing a modified
version must release their modified source under the same license.
