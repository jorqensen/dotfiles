# Keep the original command when its replacement isn't installed.
type -q bat; and abbr --add cat bat
type -q zoxide; and abbr --add cd z

if type -q eza
    abbr --add ls eza
    abbr --add ll "eza --long --header --icons"
    abbr --add la "eza --long --header --icons --all"
    abbr --add lt "eza --tree --level=2"
end

abbr --add lg lazygit
abbr --add ld lazydocker
abbr --add dr "docker run --rm -it"
