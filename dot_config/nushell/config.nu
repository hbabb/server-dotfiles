# =========================================================
# Environment
# =========================================================

# XDG base directories
$env.XDG_CONFIG_HOME = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join ".config"))
$env.XDG_CACHE_HOME = ($env.XDG_CACHE_HOME? | default ($env.HOME | path join ".cache"))
$env.XDG_DATA_HOME = ($env.XDG_DATA_HOME? | default ($env.HOME | path join ".local/share"))
$env.XDG_STATE_HOME = ($env.XDG_STATE_HOME? | default ($env.HOME | path join ".local/state"))

# Editor
if (which nvim | is-not-empty) {
    $env.EDITOR = (which nvim | get 0.path)
    $env.VISUAL = $env.EDITOR
} else if (which vi | is-not-empty) {
    $env.EDITOR = "vi"
    $env.VISUAL = "vi"
}

$env.SUDO_EDITOR = ($env.EDITOR? | default "vi")

# Pager
$env.PAGER = "less"

$env.BAT_THEME = ($env.BAT_THEME? | default "ansi")
$env.MANROFFOPT = ($env.MANROFFOPT? | default "-c")

if (which bat | is-not-empty) {
    $env.MANPAGER = "sh -c 'col -bx | bat -l man -p'"
} else if (which batcat | is-not-empty) {
    $env.MANPAGER = "batcat -l man -p"
}

# GPG
if (is-terminal --stdin) {
    $env.GPG_TTY = (^tty | str trim)
}

# 1Password SSH agent
$env.SSH_AUTH_SOCK = ($env.SSH_AUTH_SOCK? | default ($env.HOME | path join ".1password/agent.sock"))

# Path (puts ~/.local/bin first)
$env.PATH = (
    $env.PATH
    | split row (char esep)
    | prepend ($env.HOME | path join ".local/bin")
    | uniq
)

# Rust (cargo) binaries, only when Rust is installed
if ('~/.cargo/bin' | path expand | path exists) {
    $env.PATH = ($env.PATH | prepend ('~/.cargo/bin' | path expand) | uniq)
}

# Homebrew (brew shellenv has no nushell output, so set it up by hand)
if ('/home/linuxbrew/.linuxbrew/bin/brew' | path exists) {
    $env.HOMEBREW_PREFIX = '/home/linuxbrew/.linuxbrew'
    $env.HOMEBREW_CELLAR = '/home/linuxbrew/.linuxbrew/Cellar'
    $env.HOMEBREW_REPOSITORY = '/home/linuxbrew/.linuxbrew/Homebrew'
    $env.PATH = ($env.PATH | split row (char esep) | prepend ['/home/linuxbrew/.linuxbrew/bin' '/home/linuxbrew/.linuxbrew/sbin'] | uniq)
    $env.INFOPATH = ($env.INFOPATH? | default '' | split row (char esep) | where $it != '' | prepend '/home/linuxbrew/.linuxbrew/share/info' | uniq | str join (char esep))
}

# tuxedo (todo.txt)
$env.NOTES_DIR = ($env.HOME | path join "Documents/MemoryCore")
$env.TODO_DIR = ($env.NOTES_DIR | path join "Operations")
$env.TODO_FILE = ($env.TODO_DIR | path join "todo.txt")
$env.DONE_FILE = ($env.TODO_DIR | path join "done.txt")

# lf icons
if ('~/.config/lf/icons' | path expand | path exists) {
    $env.LF_ICONS = (open --raw ('~/.config/lf/icons' | path expand) | lines | str join ':')
}

# =========================================================
# fzf
# =========================================================
if (which fd | is-not-empty) {
    $env.FZF_DEFAULT_COMMAND = 'fd --type f --hidden --strip-cwd-prefix'
    $env.FZF_CTRL_T_COMMAND = $env.FZF_DEFAULT_COMMAND
}

$env.FZF_DEFAULT_OPTS = '
  --height=60%
  --layout=reverse
  --border=rounded
  --prompt=" "
  --pointer=" "
  --preview-window=right:65%:wrap:border-left
'

$env._FZF_PREVIEW_CMD = (
    if (which bat | is-not-empty) {
        'bat --color=always --style=plain,numbers --line-range=:500 {}'
    } else if (which batcat | is-not-empty) {
        'batcat --color=always --style=plain,numbers --line-range=:500 {}'
    } else {
        'cat {}'
    }
)

$env.FZF_CTRL_T_OPTS = $"--preview '($env._FZF_PREVIEW_CMD)'"

# =========================================================
# File system (Nushell's own ls, directories first)
# With no path given, each one lists the current folder.
# =========================================================
def ll [...paths] {
    if ($paths | is-empty) { ls } else { ls ...$paths } | sort-by type name | grid
}

def lla [...paths] {
    if ($paths | is-empty) { ls -a } else { ls -a ...$paths } | sort-by type name | grid
}

def lsa [...paths] {
    if ($paths | is-empty) { ls -a } else { ls -a ...$paths } | sort-by type name
}

def la [...paths] {
    if ($paths | is-empty) { ls -la } else { ls -la ...$paths } | sort-by type name
}

# =========================================================
# Core utilities
# =========================================================
alias cat = bat
alias grep = rg --color=auto
alias diff = ^diff --color=auto
alias df = ^df -h

# =========================================================
# File preview and fuzzy finder
# =========================================================

# Fuzzy find a file with a bat preview. Takes a list of files as
# input when one is piped in; otherwise fzf lists files itself.
def ff [] {
    let input = $in
    if (which fzf | is-empty) {
        error make {msg: "fzf is not installed"}
    }

    let preview = (
        if (which bat | is-not-empty) {
            'bat --style=numbers --color=always --line-range :500 {}'
        } else if (which batcat | is-not-empty) {
            'batcat --style=numbers --color=always --line-range :500 {}'
        } else {
            null
        }
    )

    if ($input | is-empty) {
        if $preview == null { ^fzf } else { ^fzf --preview $preview }
    } else {
        if $preview == null {
            $input | ^fzf
        } else {
            $input | ^fzf --preview $preview
        }
    }
}

# Open a fuzzy-found file in your editor
def eff [] {
    let file = (ff | str trim)
    if ($file | is-empty) { return }

    run-external ($env.EDITOR? | default "nvim") $file
}

# Lists files under the current directory, newest first
def _recent_files [] {
    glob **/* --no-dir
    | each {|f| {name: ($f | path relative-to $env.PWD), modified: (ls -D $f | get 0.modified)} }
    | sort-by modified --reverse
    | get name
    | str join "\n"
}

# Fuzzy find a recent file and scp it to a destination
def sff [destination?: string] {
    if $destination == null {
        error make {msg: "Usage: sff <destination> (e.g. sff host:/tmp/)"}
    }

    let file = (_recent_files | ff | str trim)
    if ($file | is-empty) { return }

    ^scp $file $destination
}

# lf file manager that cds to the last directory on exit
def --env lf [...rest] {
    let tmp = (mktemp -t)
    ^lf $"-last-dir-path=($tmp)" ...$rest
    if ($tmp | path exists) {
        let dir = (open --raw $tmp | str trim)
        rm -f $tmp
        if ($dir | path type) == "dir" and $dir != $env.PWD {
            cd $dir
        }
    }
}

# =========================================================
# Editor
# =========================================================
alias vim = nvim
alias vi = nvim

# Open nvim (current directory if no arguments)
def n [...rest] {
    if ($rest | is-empty) {
        ^nvim .
    } else {
        ^nvim ...$rest
    }
}

# =========================================================
# Tools
# =========================================================
def --wrapped d [...rest] {
    if (which docker | is-not-empty) { ^docker ...$rest } else { ^podman ...$rest }
}

def --wrapped p [...rest] {
    if (which podman | is-not-empty) { ^podman ...$rest } else { ^docker ...$rest }
}

alias r = rails
alias br = ^bin/rails

def --wrapped sail [...rest] {
    if ('sail' | path exists) { ^sh sail ...$rest } else { ^sh vendor/bin/sail ...$rest }
}

# Package Install Aliases: route through sfw when it's installed
def --wrapped npm [...rest] { if (which sfw | is-not-empty) { ^sfw npm ...$rest } else { ^npm ...$rest } }
def --wrapped npx [...rest] { if (which sfw | is-not-empty) { ^sfw npx ...$rest } else { ^npx ...$rest } }
def --wrapped pnpm [...rest] { if (which sfw | is-not-empty) { ^sfw pnpm ...$rest } else { ^pnpm ...$rest } }
def --wrapped pnpx [...rest] { if (which sfw | is-not-empty) { ^sfw pnpx ...$rest } else { ^pnpx ...$rest } }
def --wrapped yarn [...rest] { if (which sfw | is-not-empty) { ^sfw yarn ...$rest } else { ^yarn ...$rest } }
def --wrapped bun [...rest] { if (which sfw | is-not-empty) { ^sfw bun ...$rest } else { ^bun ...$rest } }
def --wrapped bunx [...rest] { if (which sfw | is-not-empty) { ^sfw bunx ...$rest } else { ^bunx ...$rest } }
def --wrapped nub [...rest] { if (which sfw | is-not-empty) { ^sfw nub ...$rest } else { ^nub ...$rest } }
def --wrapped nubx [...rest] { if (which sfw | is-not-empty) { ^sfw nubx ...$rest } else { ^nubx ...$rest } }
def --wrapped cargo [...rest] { if (which sfw | is-not-empty) { ^sfw cargo ...$rest } else { ^cargo ...$rest } }
def --wrapped uv [...rest] { if (which sfw | is-not-empty) { ^sfw uv ...$rest } else { ^uv ...$rest } }

# =========================================================
# Git
# =========================================================
alias g = git

alias gs = git status --short --branch
alias ga = git add
alias gaa = git add --all

alias gcm = git commit -m
alias gcam = git commit -a -m
alias gcad = git commit -a --amend

alias gp = git push
alias gpl = git pull --ff-only

# -F quit if one screen, -X no clear on exit
def --wrapped glog [...rest] {
    with-env {GIT_PAGER: "less -F -X"} { ^git log ...$rest }
}

def --wrapped gl [...rest] {
    with-env {GIT_PAGER: "less -F -X"} { ^git log --all --decorate --oneline --graph ...$rest }
}

alias lg = lazygit

# =========================================================
# Video
# =========================================================
alias stream = ^mpv av://v4l2:/dev/video4 --fullscreen --demuxer-lavf-o=input_format=mjpeg,framerate=30 --profile=low-latency --untimed

# =========================================================
# zoxide, Atuin and prompt
# Each tool's setup script is written into Nushell's autoload
# folder, which Nushell runs at startup. A newly installed tool
# starts working from the next new Nushell session.
# =========================================================
$env.VIRTUAL_ENV_DISABLE_PROMPT = 1

let autoload = ($nu.data-dir | path join "vendor/autoload")
mkdir $autoload

# The last line makes cd fall back to zoxide, like zd in zsh and fish
if (which zoxide | is-not-empty) {
    [(^zoxide init nushell) "export alias cd = __zoxide_z" ""]
    | str join "\n"
    | save -f ($autoload | path join "zoxide.nu")
}

if (which atuin | is-not-empty) {
    ^atuin init nu | str replace --all "get -i " "get -o " | save -f ($autoload | path join "atuin.nu")
}

if (which starship | is-not-empty) {
    ^starship init nu | save -f ($autoload | path join "starship.nu")
}
$env.config.cursor_shape.emacs = "line"
