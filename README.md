# dotfiles

My config files for every machine I use, Windows and WSL alike, managed with
[chezmoi](https://chezmoi.io). The SSH key and SSH config come from 1Password.

## How it's organised

The repo lives in `~/.local/share/chezmoi`, and `chezmoi cd` takes you there. Everything that
ends up in the home folder is in `home/`. chezmoi uses its own file names:

| Name | Meaning |
| --- | --- |
| `dot_config` | `.config` |
| `private_` | only you can access it (no effect on Windows) |
| `.tmpl` | a template, filled in on each machine |

Differences between systems are conditions in templates, such as `config.local.tmpl`.
`home/.chezmoiignore` lists files that only belong on some systems. `.isWSL` tells WSL apart
from other Linux systems.

## Ground rules

- **No secrets.** Private keys, tokens and server addresses stay in 1Password. The repo only
  refers to them.
- **Check before applying.** `chezmoi diff` shows what would change. Its output can include the
  SSH key and config, so don't share it unread.

## Everyday use

| Command | What it does |
| --- | --- |
| `chezmoi status` | Lists the files that differ |
| `chezmoi diff` | Shows what `apply` would change |
| `chezmoi edit <file>` | Opens the repo's version of a file |
| `chezmoi apply` | Copies files from the repo onto this machine |
| `chezmoi re-add` | Copies this machine's changes back into the repo (skips templates) |
| `chezmoi add <file>` | Starts managing a new file |
| `chezmoi update` | Pulls the latest version and applies it |

These may ask you to unlock 1Password. Commit and push from `chezmoi cd` as in any other repo.

`apply` also lists missing programs and skills, and how to install them. It installs nothing.
The list is in `home/.chezmoidata/dependencies.toml`.

To change `~/.ssh/config`, edit it and upload it before the next `apply`, which would otherwise
restore the old version. In WSL, use `op.exe`, and a path Windows can read.

```sh
op document edit ssh-config ~/.ssh/config --vault Personal
```

## Setting up a new machine

1. Install Git, [1Password](https://1password.com/downloads), the
   [1Password CLI](https://developer.1password.com/docs/cli/get-started) and
   [chezmoi](https://chezmoi.io/install). WSL needs only Git and chezmoi, because it uses the
   Windows 1Password.
2. In 1Password, go to **Settings > Developer** and turn on **Integrate with 1Password CLI**.
3. Open a new terminal and run:
   ```sh
   chezmoi init --apply jorqensen
   ```
   This clones over HTTPS, because the SSH key isn't there yet.
4. Install anything it lists as missing.
5. Let Git push over SSH: run `chezmoi cd`, then
   `git remote set-url origin git@github.com:jorqensen/dotfiles.git`.
6. Check that it works. `ssh -T git@github.com` should greet you by username. Make a test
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
  loads only the skills listed in `home/.chezmoidata/dependencies.toml`.
- Skills are installed with the [skills CLI](https://skills.sh), so Claude Code and OpenCode
  share one copy. They live in `~/.agents/skills`, with links to them in `~/.claude/skills`.
- Skills don't update automatically. Run `npx skills update -g` on each machine, in both
  Windows and WSL.
- Changing settings with `/model` or `/config` only affects that machine. `chezmoi diff` then
  shows `settings.json`, and `chezmoi re-add ~/.claude/settings.json` brings the change into
  the repo.
