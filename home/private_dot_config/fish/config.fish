set -g fish_greeting

if status is-interactive
    type -q zoxide; and zoxide init fish | source
    type -q starship; and starship init fish | source
end
