# dotfiles

My config for Git, SSH, Starship, Claude Code and OpenCode on Windows and WSL, plus fish on WSL,
managed with [chezmoi](https://chezmoi.io). My SSH key and SSH config stay in 1Password, and
chezmoi fetches them when it runs.

Feel free to copy anything useful. Don't apply the whole repo as is, though: it needs my
1Password vault and sets up Git with my name and email.

- [Everyday use](#everyday-use)
- [Setting up a new machine](#setting-up-a-new-machine)
- [Good to know](#good-to-know)

## Everyday use

| Command | What it does |
| --- | --- |
| `chezmoi diff` | Shows what `apply` would change |
| `chezmoi apply` | Copies files from the repo to this machine |
| `chezmoi edit <file>` | Edits the repo's version of a file |
| `chezmoi re-add` | Saves this machine's changes to the repo (skips templates) |
| `chezmoi add <file>` | Starts managing a new file |
| `chezmoi update` | Pulls the latest version and applies it |
| `chezmoi cd` | Opens the repo, where you can commit and push |

1Password may ask you to unlock it. `chezmoi diff` can print the SSH key, so read the output
before sharing it.

## Setting up a new machine

1. Install Git, [chezmoi](https://chezmoi.io/install), [1Password](https://1password.com/downloads)
   and the [1Password CLI](https://developer.1password.com/docs/cli/get-started). WSL only needs
   Git and chezmoi, since it uses 1Password from Windows.
2. In 1Password, turn on **Settings > Developer > Integrate with 1Password CLI**.
3. In a new terminal, run:
   ```sh
   chezmoi init --apply jorqensen
   ```
4. Install anything it lists as missing.
5. Run `chezmoi cd`, then switch the repo to SSH so you can push:
   ```sh
   git remote set-url origin git@github.com:jorqensen/dotfiles.git
   ```
6. Run `ssh -T git@github.com`. It should greet you by username.

## Good to know

### Git

Delete `~/.gitconfig` if it exists, because it overrides the settings in `~/.config/git/`.

### SSH config

`~/.ssh/config` lives in 1Password. After editing it, upload it before the next `apply`, or
your changes will be overwritten:

```sh
op document edit ssh-config ~/.ssh/config --vault Personal
```

In WSL, use `op.exe` and a path Windows can read.

### Claude Code

Skills don't update on their own. Run `npx skills update -g` in both Windows and WSL.

Changes made with `/model` or `/config` stay on that machine until you save them to the repo:

```sh
chezmoi re-add ~/.claude/settings.json
```

## License

[MIT](LICENSE)
