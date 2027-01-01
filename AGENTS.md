# AGENTS.md

Personal dotfiles for Windows and WSL, managed with chezmoi. This repo is public.

## Layout

- `home/` is the chezmoi source root (set in `.chezmoiroot`). Files outside it are never applied.
- `home/.chezmoi.toml.tmpl` defines `.isWSL`. Run `chezmoi init` after changing it.
- `home/.chezmoiignore` skips files that don't belong on the current system.
- `home/.chezmoidata/dependencies.toml` lists required programs and skills. `apply` reports missing
  ones through `.chezmoiscripts/` and `.chezmoitemplates/missing-dependencies`, but installs nothing.
- `home/dot_claude/CLAUDE.md` is the global config installed to `~/.claude/`, not instructions for
  this repo.

File names follow chezmoi: `dot_` becomes `.`, `private_` restricts access, `.tmpl` is a template.

## Rules

- Never commit secrets or server addresses. Reference them from 1Password in a template, as
  `home/private_dot_ssh/` does.
- `chezmoi diff`, `cat` and `apply --verbose` can print the SSH private key. Limit them to the
  files you changed, such as `chezmoi diff ~/.config/git/config`.
- Edit files in `home/`, not their copies in the home folder. Don't run `chezmoi apply` unless asked.
- Put system differences in template conditions using `.chezmoi.os` and `.isWSL`.
- The dependency template's output must run in both sh and PowerShell.
- Use LF line endings and Conventional Commits.

## Checking changes

- Template: `chezmoi execute-template --file <path>`. Don't run it on `private_dot_ssh/`.
- Managed file: `chezmoi diff <target>`.
