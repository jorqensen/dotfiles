# dotfiles

My config files for every machine I use, Windows and WSL alike. Nothing here installs or
runs by itself. Two small scripts copy files between this repo and the home folder, and only
when I ask them to.

## How it's organised

The repo is split into folders called layers. Each layer copies the layout of the home
folder, so a file's place in the layer tells you where it goes. For example,
`wsl/.config/git/config.local` ends up at `~/.config/git/config.local`.

| Layer | Used on |
| --- | --- |
| `shared/` | every machine |
| `windows/`, `wsl/`, `linux/` | that kind of system (`linux` means Linux outside WSL) |
| `arch/`, `debian/`, … | that Linux distribution, in WSL or not |
| `hosts/<hostname>-<platform>/` | one specific machine, e.g. `hosts/mylaptop-wsl/` |

A machine uses `shared/` first, then its system, then its distribution, then its own host
folder. If the same file appears in two layers, the later one wins. The scripts work out the
hostname and system on their own, and `status` shows which layers a machine uses.

Most files belong in `shared/`. Only create another layer when a machine really needs
something different.

## Ground rules

- **Keep machine differences small.** Many tools can load a second file, such as Git's
  `[include]`. Keep the main file in `shared/`, and put only the difference in a small extra
  file in the system or host layer. Replace a whole file only when there's no other way.
- **No secrets.** Private keys, tokens and server addresses never go in this repo.
- **Check before committing.** The scripts only copy files. Review the changes with
  `git diff` before committing.

## Everyday use

Run `.\sync.ps1 <command>` on Windows and `./sync.sh <command>` in WSL or Linux.

| Command | What it does |
| --- | --- |
| `status` (default) | Shows which layers this machine uses and whether each file is the `same`, `differs` or is `missing` here. Layers shown dimmed have no folder yet. Without a command, the scripts show this plus a list of commands. |
| `diff [path…]` | Shows what differs between this machine and the repo. Lines marked `+` are what this machine has. |
| `pull [path…]` | Copies files from the repo onto this machine. |
| `collect [path…]` | Copies this machine's files back into the repo, into the layer they came from. |
| `check [path…]` | Shows whether the programs, files and Claude Code plugins the dotfiles need are here, and how to fix what's missing. It installs nothing. |

Paths start from the home folder, e.g. `./sync.sh pull .config/git/config`. Leave the path
out to cover every file.

Three common tasks:
- **Changed a setting on one machine and want it everywhere:** run `collect`, check
  `git diff`, commit and push. Then `git pull` and `pull` on the other machines.
- **Adding a new file:** copy it into the right layer at the same path it has under the home
  folder, then commit.
- **A dotfile needs something new, such as a plugin:** add a line to `dependencies.conf`, then
  commit. `check` marks Claude Code plugins that are switched on but not in that file as
  `unlisted`, and `pull` tells you when something is missing.

## Setting up a new machine

1. Install Git. On Windows, open a new terminal afterwards.
2. Copy the private key `~/.ssh/jorqensen` over from another machine, never via the internet.
   Then add this to `~/.ssh/config` so GitHub uses that key:
   ```
   Host github.com
       HostName github.com
       User git
       IdentityFile ~/.ssh/jorqensen
       IdentitiesOnly yes
   ```
   In WSL or Linux, also run `chmod 600 ~/.ssh/jorqensen` so only you can read the key.
3. Clone the repo and copy everything into place:
   ```sh
   git clone git@github.com:jorqensen/dotfiles.git ~/dotfiles
   cd ~/dotfiles && ./sync.sh pull        # Windows: .\sync.ps1 pull
   ```
4. Install what the dotfiles need. `check` lists anything missing and how to fix it. Follow the
   fixes, log in to Claude Code before installing its plugins, and run `check` again until
   everything is `ok`. Installing plugins changes `~/.claude/settings.json`, so the last line
   copies the repo's version back:
   ```sh
   ./sync.sh check                        # Windows: .\sync.ps1 check
   ./sync.sh pull .claude/settings.json   # Windows: .\sync.ps1 pull .claude/settings.json
   ```
5. Check that it works. `ssh -T git@github.com` should greet you by username. Make a test
   commit, and `git log --show-signature -1` should say `Good "git" signature`.

## Notes

### Git
- All Git config lives in `~/.config/git/`. Make sure there is no `~/.gitconfig`: Git would
  read it as well and let it override these settings.
- `config.local` holds the settings for one kind of system, and `config` loads it last.
- On Windows, `config.local` stops Git from changing line endings, which the Windows installer
  does by default. Files then stay identical on Windows and WSL.
- In WSL, `config.local` loads `windows-drive.gitconfig` for repos on the Windows drive
  (`/mnt/...`). Without it, every file in those repos shows up as changed, because Windows
  drives don't store Linux file permissions.
- Commits and tags are signed with the SSH key, and GitHub shows them as verified.
  `allowed_signers` only lets you check signatures locally. It contains nothing secret.

### Claude Code
- Syncing skills, plugins and connectors from claude.ai is turned off, so every machine
  loads only the plugins listed in `dependencies.conf`.
- The `jorqensen-skills` and `humanizer` plugins update automatically. Plugins from outside
  Anthropic's own collection don't do that unless it's switched on, and `settings.json`
  switches it on for these two.
- Changing settings with `/model`, `/config` or plugin commands only affects that machine.
  `status` then shows `settings.json` as `differs`, and `collect` brings the change into the
  repo.
