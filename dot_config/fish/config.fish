# If not running interactively, don't do anything
if not status is-interactive
    return
end

# =========================================================
# Environment
# =========================================================

# XDG base directories
set -q XDG_CONFIG_HOME; or set -gx XDG_CONFIG_HOME $HOME/.config
set -q XDG_CACHE_HOME; or set -gx XDG_CACHE_HOME $HOME/.cache
set -q XDG_DATA_HOME; or set -gx XDG_DATA_HOME $HOME/.local/share
set -q XDG_STATE_HOME; or set -gx XDG_STATE_HOME $HOME/.local/state

# Editor
if type -q nvim
    set -gx EDITOR (command -v nvim)
    set -gx VISUAL $EDITOR
else if type -q vi
    set -gx EDITOR vi
    set -gx VISUAL vi
end

set -gx SUDO_EDITOR $EDITOR

# Pager
set -gx PAGER less

set -q BAT_THEME; or set -gx BAT_THEME ansi
set -q MANROFFOPT; or set -gx MANROFFOPT -c

if type -q bat
    set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
else if type -q batcat
    set -gx MANPAGER "batcat -l man -p"
end

# GPG
if isatty stdin
    set -gx GPG_TTY (tty)
end

# 1Password SSH agent
set -q SSH_AUTH_SOCK; or set -gx SSH_AUTH_SOCK $HOME/.1password/agent.sock

# Path (puts ~/.local/bin first)
fish_add_path --global --move $HOME/.local/bin

# Homebrew
if test -x /home/linuxbrew/.linuxbrew/bin/brew
    /home/linuxbrew/.linuxbrew/bin/brew shellenv fish | source
end

# tuxedo (todo.txt)
set -gx NOTES_DIR $HOME/Documents/MemoryCore
set -gx TODO_DIR $NOTES_DIR/Operations
set -gx TODO_FILE $TODO_DIR/todo.txt
set -gx DONE_FILE $TODO_DIR/done.txt

# lf icons
if test -f ~/.config/lf/icons
    set -gx LF_ICONS (cat ~/.config/lf/icons | tr '\n' ':')
end

# =========================================================
# fzf
# =========================================================
if type -q fd
    set -gx FZF_DEFAULT_COMMAND 'fd --type f --hidden --strip-cwd-prefix'
    set -gx FZF_CTRL_T_COMMAND $FZF_DEFAULT_COMMAND
end

set -gx FZF_DEFAULT_OPTS '
  --height=60%
  --layout=reverse
  --border=rounded
  --prompt=" "
  --pointer=" "
  --preview-window=right:65%:wrap:border-left
'

if type -q bat
    set -gx _FZF_PREVIEW_CMD 'bat --color=always --style=plain,numbers --line-range=:500 {}'
else if type -q batcat
    set -gx _FZF_PREVIEW_CMD 'batcat --color=always --style=plain,numbers --line-range=:500 {}'
else
    set -gx _FZF_PREVIEW_CMD 'cat {}'
end

set -gx FZF_CTRL_T_OPTS "--preview '$_FZF_PREVIEW_CMD'"

# =========================================================
# Tools (each only if installed)
# =========================================================
if type -q fzf
    fzf --fish | source
end

if type -q mise
    mise activate fish | source
end

if type -q zoxide
    zoxide init fish | source
end

# =========================================================
# File system
# =========================================================
if type -q eza
    # Better ls
    alias ls 'eza -lh --group-directories-first --icons=auto --git'
    alias ll 'eza --icons auto'
    alias lla 'll -a'
    alias lsa 'ls -a'
    # Detailed listing including hidden files
    alias la 'eza -lah --icons=auto --git --group-directories-first'
    alias lt 'eza --tree --level=5 --long --icons --git --group-directories-first -I "node_modules|.venv"'
    alias lta 'lt -a -I ".git|.jj|node_modules|.venv"'
    # Tree view
    alias tree 'eza --tree --icons=auto'
end

# =========================================================
# Core utilities
# =========================================================
if type -q bat
    alias cat bat
else if type -q batcat
    # Debian/Ubuntu name the bat binary "batcat"
    alias cat batcat
end

if type -q rg
    alias grep 'rg --color=auto'
end

# Only add --color if this diff supports it (GNU diff does)
if diff --color=auto /dev/null /dev/null &>/dev/null
    alias diff 'diff --color=auto'
end

alias df 'df -h'

# =========================================================
# Navigation
# =========================================================

# Fish doesn't allow a function (or alias) named `-`, so this is an
# abbreviation: typing `-` and pressing Enter or Space expands it to `cd -`.
abbr --add -- - 'cd -'
alias .. 'cd ..'
alias ... 'cd ../..'
alias .... 'cd ../../..'

# =========================================================
# File preview and fuzzy finder
# =========================================================
function ff --description 'Fuzzy find a file with a bat preview'
    if not type -q fzf
        echo "Error: fzf is not installed" >&2
        return 127
    end

    if type -q bat
        fzf --preview 'bat --style=numbers --color=always --line-range :500 {}'
    else if type -q batcat
        fzf --preview 'batcat --style=numbers --color=always --line-range :500 {}'
    else
        fzf
    end
end

function eff --description 'Open a fuzzy-found file in your editor'
    set -l file (ff); or return
    test -n "$file"; or return

    set -l editor $EDITOR
    test -n "$editor"; or set editor nvim

    $editor $file
end

# Lists files under the current directory, newest first.
function _recent_files
    if find . -type f -printf '' &>/dev/null
        find . -type f -printf '%T@\t%p\n' | sort -rn | cut -f2-
    else if type -q stat
        switch (uname -s)
            case Darwin FreeBSD
                find . -type f -exec stat -f '%m\t%N' {} + | sort -rn | cut -f2-
            case '*'
                find . -type f -exec stat -c '%Y\t%n' {} + | sort -rn | cut -f2-
        end
    else
        find . -type f
    end
end

function sff --description 'Fuzzy find a recent file and scp it to a destination'
    if test (count $argv) -eq 0
        echo "Usage: sff <destination> (e.g. sff host:/tmp/)" >&2
        return 1
    end

    set -l file (_recent_files | ff); or return
    test -n "$file"; or return

    scp $file $argv[1]
end

function lf --description 'lf file manager that cds to the last directory on exit'
    set -l tmp (mktemp)
    command lf -last-dir-path="$tmp" $argv
    if test -f "$tmp"
        set -l dir (command cat "$tmp")
        rm -f "$tmp"
        if test -d "$dir"; and test "$dir" != (pwd)
            cd "$dir"
        end
    end
end

# =========================================================
# Smart directory navigation
# =========================================================
if type -q zoxide
    function zd --description 'cd that falls back to zoxide'
        if test (count $argv) -eq 0
            builtin cd ~; or return
            return
        end

        if test (count $argv) -eq 1; and test -d "$argv[1]"
            builtin cd "$argv[1]"; or return
            return
        end

        if not z $argv
            echo "Error: Directory not found: $argv" >&2
            return 1
        end

        printf "󱞩 "
        pwd
    end

    alias cd zd
end

# =========================================================
# Editor
# =========================================================
if type -q nvim
    alias vim nvim
    alias vi nvim

    function n --description 'Open nvim (current directory if no arguments)'
        if test (count $argv) -eq 0
            command nvim .
        else
            command nvim $argv
        end
    end
end

# =========================================================
# Tools
# =========================================================
if type -q docker
    alias d docker
else if type -q podman
    alias d podman
end

if type -q podman
    alias p podman
else if type -q docker
    alias p docker
end

if type -q rails
    alias r rails
    alias br bin/rails
end

function sail --description 'Run Laravel Sail'
    if test -f sail
        sh sail $argv
    else
        sh vendor/bin/sail $argv
    end
end

# Package Install Aliases
if type -q sfw
    alias npm 'sfw npm'
    alias npx 'sfw npx'
    alias pnpm 'sfw pnpm'
    alias pnpx 'sfw pnpx'
    alias yarn 'sfw yarn'
    alias bun 'sfw bun'
    alias bunx 'sfw bunx'
    alias nub 'sfw nub'
    alias nubx 'sfw nubx'
    alias cargo 'sfw cargo'
    alias uv 'sfw uv'
end

# =========================================================
# Git
# =========================================================
if type -q git
    alias g git

    alias gs 'git status --short --branch'
    alias ga 'git add'
    alias gaa 'git add --all'

    alias gcm 'git commit -m'
    alias gcam 'git commit -a -m'
    alias gcad 'git commit -a --amend'

    alias gp 'git push'
    alias gpl 'git pull --ff-only'

    alias glog 'GIT_PAGER="less -F -X" git log'
    alias gl 'GIT_PAGER="less -F -X" git log --all --decorate --oneline --graph'
end

if type -q lazygit
    alias lg lazygit
end

# =========================================================
# Video
# =========================================================
alias stream 'mpv av://v4l2:/dev/video4 --fullscreen --demuxer-lavf-o=input_format=mjpeg,framerate=30 --profile=low-latency --untimed'

# =========================================================
# Atuin (binds Up and Ctrl+R)
# =========================================================
if type -q atuin
    atuin init fish | source
end

# =========================================================
# Prompt (last)
# =========================================================
set -gx VIRTUAL_ENV_DISABLE_PROMPT 1

if type -q starship
    starship init fish | source
end
function _line_cursor --on-event fish_prompt; printf "\e[6 q"; end
