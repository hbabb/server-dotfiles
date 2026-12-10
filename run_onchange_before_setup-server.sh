#!/usr/bin/env bash
# Sets up a Debian 13 server: Docker, Doppler, the shells and Neovim.
# chezmoi runs this before it writes the configs, and again whenever this file changes.
set -euo pipefail

echo "== Debian packages"
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg git gcc unzip \
  zsh zsh-autosuggestions fish atuin zoxide eza bat fzf ripgrep fd-find

# Debian names these two batcat and fdfind; the shell configs use bat and fd
mkdir -p ~/.local/bin
ln -sf /usr/bin/batcat ~/.local/bin/bat
ln -sf /usr/bin/fdfind ~/.local/bin/fd

echo "== Docker repository"
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<REPO
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
REPO

echo "== Doppler repository"
curl -fsSL https://packages.doppler.com/public/cli/gpg.DE2A7741A397C129.key |
  sudo gpg --dearmor --yes -o /usr/share/keyrings/doppler-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/doppler-archive-keyring.gpg] https://packages.doppler.com/public/cli/deb/debian any-version main" |
  sudo tee /etc/apt/sources.list.d/doppler-cli.list >/dev/null

echo "== Nushell repository"
curl -fsSL https://apt.fury.io/nushell/gpg.key |
  sudo gpg --dearmor --yes -o /etc/apt/keyrings/fury-nushell.gpg
echo "deb [signed-by=/etc/apt/keyrings/fury-nushell.gpg] https://apt.fury.io/nushell/ /" |
  sudo tee /etc/apt/sources.list.d/fury-nushell.list >/dev/null

echo "== Docker, Doppler and Nushell"
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin doppler nushell
sudo usermod -aG docker "$USER"

# Debian's starship is too old for starship.toml
echo "== Starship"
curl -fsSL https://starship.rs/install.sh | sudo sh -s -- --yes

# Debian's Neovim is too old for LazyVim
echo "== Neovim"
curl -fL -o /tmp/nvim.tar.gz \
  https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
sudo rm -rf /opt/nvim-linux-x86_64
sudo tar -C /opt -xzf /tmp/nvim.tar.gz
sudo ln -sf /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim
rm /tmp/nvim.tar.gz

echo "== Login shell"
sudo usermod --shell /usr/bin/zsh "$USER"

echo "Done. Log out and back in."
