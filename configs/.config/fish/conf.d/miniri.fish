if status is-interactive
    set -g fish_greeting
    if test "$TERM" != linux; and type -q starship
        starship init fish | source
    end
end
