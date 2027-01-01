function rm --wraps rm --description 'rm with guardrails'
    set -l protected / /bin /boot /dev /etc /home /lib /lib64 /opt /proc /root \
        /run /sbin /srv /sys /usr /var /mnt /mnt/c $HOME

    for arg in $argv
        string match -q -- '-*' $arg; and continue
        set -l p (realpath -m -- $arg)
        if contains -- $p $protected
            echo "rm: refusing to remove protected path '$arg' ($p)" >&2
            return 1
        end
    end

    if test "$PWD" = /
        read -l -P "You're in /. Really run: rm $argv ? [y/N] " ans
        string match -qi y -- $ans; or return 1
    end

    command rm -I $argv
end
