# Dotfiles shortcuts

Quick reference for shell aliases, fzf, tmux, and CLI commands installed by this repo.

**Profiles:** `devbox` and `desktop` get the full set (fzf, zoxide, eza, trash). `server` gets a slimmer shell file (no fzf, zoxide, or `del`). See [Server profile](#server-profile) at the bottom.

---

## dotfiles CLI

Available after the first install as `dotfiles` (`~/.local/bin/dotfiles`).

| Command | What it does |
|---------|----------------|
| `dotfiles update` | Pull repo, refresh configs, update software older than 15 days |
| `dotfiles update --config-only` | Pull repo and refresh configs only |
| `dotfiles update --force` | Discard repo changes, pull, full reinstall |
| `dotfiles status` | Profile, nvim, fetch, versions, last updated |
| `dotfiles install lazyvim` | Install full LazyVim |
| `dotfiles install lazyvim-lite` | Install LazyVim lite |
| `dotfiles install fetch` | Install fastfetch banner (interactive picker) |
| `dotfiles sync lazyvim` | Headless Lazy! sync (apply `lazy-lock.json`) |
| `dotfiles sync lazyvim-lite` | Same for LazyVim lite |
| `dotfiles uninstall` | Interactive undo: dry-run, uninstall, or purge |
| `dotfiles uninstall lazyvim` | Remove LazyVim/lite; switch nvim to nvim-plain |
| `dotfiles uninstall <software>` | Remove one tool (see `dotfiles uninstall --list`) |

First-time full install: `./devbox.sh`, `./desktop.sh`, or `./server.sh` (no flags).

Other useful scripts:

| Command | What it does |
|---------|----------------|
| `dotfiles update` | Also refreshes Cursor, Codex, and Claude rules and settings (devbox/desktop) |
| `scripts/nvim-profile.sh status` | Show current nvim profile |
| `scripts/<tool>-install-update.sh` | Upgrade one tool directly |

---

## fzf key bindings

Installed by `./devbox.sh` / `./desktop.sh` via `fzf install --all`. Active in interactive bash when fzf is on PATH.

| Key | Action |
|-----|--------|
| `Ctrl+R` | Fuzzy search bash history |
| `Ctrl+T` | Fuzzy pick a file or directory; insert path at cursor |
| `Alt+C` | Fuzzy cd into a directory |
| `**` + `Tab` | Fuzzy path completion |

### While a fuzzy list is open

| Key | Action |
|-----|--------|
| `Ctrl+J` / `Ctrl+K` or arrows | Move selection |
| `Enter` | Accept selection |
| `Esc` | Cancel |
| `Ctrl+/` | Toggle preview window |
| `Ctrl+U` | Clear query |
| `Tab` | Multi-select toggle (when `-m` is enabled) |
| `Shift+Tab` | Multi-select backward |
| `Ctrl+R` (in history search) | Toggle sort by recency vs score |

### dotfiles fzf tuning (devbox/desktop)

When `fd`, `bat`, and `eza` are installed, dotfiles sets:

| Setting | Effect |
|---------|--------|
| `FZF_DEFAULT_COMMAND` | `fd --type f` for files (`ff`, default fzf) |
| `FZF_CTRL_T_COMMAND` | `fd` files + directories for `Ctrl+T` path insert |
| `FZF_ALT_C_COMMAND` | `fd --type d` for `Alt+C` |
| `FZF_CTRL_T_OPTS` | `bat` preview on file pick |
| `FZF_ALT_C_OPTS` | `eza` listing preview on directory pick |
| `FZF_DEFAULT_OPTS` | 40% height, reverse layout, border, right preview pane |

---

## fzf commands (devbox/desktop)

Custom helpers in `home/.shell_aliases_interactive.sh`:

| Command | What it does |
|---------|----------------|
| `ff` | File browser with `bat` preview (uses `fd` when available) |
| `fcd` | Fuzzy pick a directory under cwd and `cd` into it |
| `fe` | Fuzzy pick a file and open in `$EDITOR` (default `nvim`) |
| `fkill` | Fuzzy pick process(es) to kill (default signal 9) |
| `fkill 15` | Same, but send SIGTERM instead |
| `ftldr` | Fuzzy pick a tldr page (`ftldr tar` still works like `tldr tar`) |
| `tldr` | No args: same fuzzy picker as `ftldr`; with args: tealdeer (`tldr tar`, `tldr --update`) |
| `fssh` | Fuzzy pick a `Host` from `~/.ssh/config` and `ssh` to it |
| `tldr cmd` | Show example-focused help for a command |
| `tldr dotfiles` | Dotfiles CLI cheat sheet (custom page from this repo) |
| `tldr --update` | Refresh cached tldr pages |

### fzf tips that work well here

**Open a file found by content (needs `rg`):**

```bash
nvim $(rg -l 'searchterm' | fzf)
```

**Edit several files at once:**

```bash
# Add to a one-off command:
fd -e md | fzf -m | xargs nvim
```

**tldr page picker:**

```bash
ftldr                  # fuzzy list of all cached pages (tldr with no args does the same)
tldr dotfiles          # dotfiles CLI cheat sheet
tldr tar               # direct lookup
tldr --update          # refresh pages (also runs on install)
```

**Git log picker (optional; lazygit covers most git UI):**

```bash
git log --oneline --color=always |
  fzf --ansi --preview 'git show --color=always {1}' |
  awk '{print $1}'
```

**Man page search (needs `man` installed):**

```bash
man -k . 2>/dev/null | awk -F' - ' '{print $1}' |
  fzf --preview 'man {} 2>/dev/null | bat --color=always' |
  xargs man
```

**Paste multiple paths at the cursor:**

```bash
export FZF_CTRL_T_OPTS="$FZF_CTRL_T_OPTS --multi"
# Then Ctrl+T, Tab to select several files, Enter inserts all
```

**fcd vs Alt+C vs zoxide:**

| Tool | Best for |
|------|----------|
| `z foo` / `cd foo` | Jump to a dir you have visited before (zoxide) |
| `Alt+C` | Explore and cd under the current directory |
| `fcd` | Same idea as `Alt+C`, but as an explicit command |

---

## SSH (devbox/desktop)

Hosts live in `~/.ssh/config` (template: `home/.ssh/config.example` in the repo).

| Command | What it does |
|---------|----------------|
| `fssh` | Fuzzy pick a `Host` alias and connect (`ssh` with extra args: `fssh -L 8080:localhost:80`) |
| `sshk host` | Kitty only: `kitten ssh host` (terminfo sync) |
| `NO_TMUX=1 ssh host` | SSH without tmux autostart |

Example `~/.ssh/config`:

```
Host office
  HostName office.example.com
  User numan

Host vps
  HostName 1.2.3.4
  User root
```

Then run `fssh`, type `office`, Enter. Preview pane shows `ssh -G` resolved settings for the selected host.

---

## Navigation and cd (devbox/desktop)

`cd` is overridden to use zoxide when installed.

| Command | What it does |
|---------|----------------|
| `cd dir` | Normal cd if `dir` exists; otherwise `z dir` (fuzzy memory) |
| `cd` | Go home |
| `cd -` | Previous directory |
| `..` | `cd ..` |
| `...` | `cd ../..` |
| `....` | `cd ../../..` |
| `-` | `cd -` (previous directory) |
| `mkcd dir` | `mkdir -p dir` and `cd dir` |

---

## Listing files

### devbox / desktop (with eza)

| Alias | What it does |
|-------|----------------|
| `ls` | Long list, human sizes, dirs first, git status, icons |
| `lsa` | Same, including hidden |
| `lt` | Tree view, depth 2 |
| `lta` | Tree view, depth 2, including hidden |

### server (GNU ls stand-in)

| Alias | What it does |
|-------|----------------|
| `ls` | Long list, human sizes, dirs first, color |
| `lsa` | Same, including hidden |
| `lt` | Two-level directory listing |
| `lta` | Two-level listing, including hidden |

---

## Files, trash, and grep

| Command | What it does |
|---------|----------------|
| `del path` | Move to trash via `trash-put` (devbox/desktop only) |
| `rm` | Still normal `rm` (not overridden) |
| `grep` / `fgrep` / `egrep` | Color always on |

---

## fastfetch banner

| Command | What it does |
|---------|----------------|
| `fetch` | Run boxed fastfetch banner (same art as tmux) |
| `fastfetch` | No args: boxed banner. With args: real fastfetch |

Login banner runs once per shell unless skipped (see [Environment toggles](#environment-toggles)).

Install fetch config: `./install-fetch.sh` or `./server.sh --fetch`.

---

## tmux

Default prefix: `Ctrl+b` (tmux default).

| Key / action | What it does |
|--------------|----------------|
| `tmux` | Attach to the running tmux, or create `default` (like the SSH autostart); `tmux new -s NAME` still makes another session |
| `prefix + Shift + I` | Install tmux plugins (TPM; run once after install) |
| `prefix + r` | Reload `~/.tmux.conf` (`dotfiles update` does this for running servers) |
| `prefix + c` | New window (shows fastfetch banner, then shell) |
| `prefix + %` | Split pane horizontally |
| `prefix + "` | Split pane vertically |
| `prefix + x` | Kill pane (no confirmation) |
| Mouse wheel | Scroll tmux history (not shell history) |
| Copy mode `v` | Begin selection (vi keys) |
| Copy mode `y` | Copy selection |

Shell alias: `tmux` runs `tmux -u` (UTF-8).

SSH autostart: interactive SSH sessions attach to or create tmux automatically. Disable with `NO_TMUX=1` (see below).

---

## Kitty

| Command | What it does |
|---------|----------------|
| `sshk host` | `kitten ssh host` (only if Kitty `kitten` is installed) |

See [SSH (devbox/desktop)](#ssh-devboxdesktop) for `fssh` and `~/.ssh/config`.

---

## Desktop

| Command | What it does |
|---------|----------------|
| `alert` | Desktop notification for the previous command (needs `notify-send`) |

Append `; alert` or `&& alert` to long commands to get notified when they finish.

---

## Environment toggles

Set on the `ssh`/`bash` command line or export in the session.

| Variable | Effect |
|----------|--------|
| `NO_TMUX=1` | Skip tmux autostart on SSH (`NO_TMUX=1 ssh host`) |
| `NO_FETCH=1` | Skip login fastfetch banner |
| `EDITOR` | Default editor for `fe` and git (default: `nvim`) |

---

## Neovim profiles

| Command | What it does |
|---------|----------------|
| `scripts/nvim-profile.sh status` | Show active profile |
| `scripts/nvim-profile.sh none` | Plain nvim config |
| `scripts/nvim-profile.sh lazyvim` | Full LazyVim |
| `scripts/nvim-profile.sh lazyvim-lite` | LazyVim without Mason/LSP/Node |

Install profiles: `dotfiles install lazyvim` or `dotfiles install lazyvim-lite`.
After pull: `dotfiles sync lazyvim` or `dotfiles sync lazyvim-lite` (applies `lazy-lock.json`).
Bump plugin pins: `:Lazy update` in nvim on one machine, commit lock, sync on others.

---

## Server profile

`server.sh` copies a slimmer `~/.shell_aliases_interactive.sh`. Compared to devbox/desktop:

| Feature | server |
|---------|--------|
| fzf (`ff`, `fcd`, `fe`, `fkill`, `fssh`, key bindings) | No |
| zoxide (`cd` override) | No |
| `del` (trash-put) | No |
| eza | No (GNU `ls` aliases instead) |
| `sshk` | No |
| `fetch` / fastfetch wrapper | Yes (if fastfetch installed) |
| `btop` | Yes (GitHub binary; `~/.config/btop/btop.conf` copied) |
| `gdu` | Yes (GitHub binary; `~/.install-scripts/gdu-install-update.sh` after copy-install) |
| `.gitconfig` | Copied (not symlinked) |
| `..`, `mkcd`, `alert`, tmux alias | Yes |

Server hosts can still use `dotfiles` if the clone remains, or the copy under `~/.install-scripts/dotfiles-cli/` after `server.sh`.
