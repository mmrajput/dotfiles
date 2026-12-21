# dotfiles

Portable development environment for Azure, Kubernetes and infrastructure as code.
It runs as a dev container on WSL, so a new laptop needs only this repo and your logins.

## How it works

```
WSL (host)                             Dev container
~/dotfiles          -- builds -->      CLI tools, Claude Code, shell config
your repos folder   -- mounted -->     /workspaces
logins and state    -- mounted -->     home directory
```

Tools live in the image. Logins, Claude Code sessions and repositories stay on the host,
so rebuilding the image does not delete them.

## Setup on a new machine

You need:

- WSL2 with Ubuntu
- Docker, available as `docker` in WSL (Docker Desktop with WSL integration, or Docker Engine)
- Node.js in WSL and the dev container CLI: `npm install -g @devcontainers/cli`

Then run in WSL:

```bash
git clone https://github.com/mmrajput/dotfiles.git ~/dotfiles
echo 'alias dcs="bash ~/dotfiles/scripts/dev-shell.sh"' >> ~/.bashrc
source ~/.bashrc
dcs
```

The first `dcs` asks which folder holds your cloned repos, then builds the image and opens
a shell in the container. The container user gets the same name as your WSL user.

Log in once per machine, inside the container:

```bash
az login
gh auth login
claude
```

## Daily use

| Command (in WSL) | What it does |
|------------------|--------------|
| `dcs` | Opens a shell in the container and starts it if needed |
| `dcs --repos <folder>` | Changes the repos folder, active after the next rebuild |
| `bash ~/dotfiles/scripts/dev-rebuild.sh` | Rebuilds the image safely |

Your repos are in `/workspaces`. New ones appear there without a rebuild.
If `/workspaces/.envrc` exists, every new shell loads it.

## Rebuilding the image

Close Claude Code, then run in WSL:

```bash
bash ~/dotfiles/scripts/dev-rebuild.sh
```

The script builds the new image first. It then backs up the Claude Code state, saves the old
container as `devcontainer-rollback:latest`, replaces it and checks that all sessions are visible.
If a step before the replacement fails, the old container stays.

Do not use "Rebuild Container" in VS Code or `docker rm`: they skip the backup and the snapshot.
Anything installed by hand in the container is lost on a rebuild, so add it to the Dockerfile.

## What is stored on the host

| Host path | Content | In the container |
|-----------|---------|------------------|
| Folder chosen at the first `dcs` | Repositories | `/workspaces`, writable |
| `~/.claude-devcontainer` | Claude Code sessions, memory, settings, login | `~/.claude`, writable |
| `~/.azure` | Azure CLI login | writable |
| `~/.config` | GitHub CLI login, tool settings, Terraform provider cache | writable |
| `~/.kube` | Kubeconfig | read-only |
| `~/.ssh` | SSH keys | read-only |
| `~/.gitconfig` | Git settings | read-only |
| `~/.claude-backups` | Last 10 backups of the Claude Code state | not mounted |

Because `~/.kube` is read-only, commands that write to it, such as `az aks get-credentials`,
do not work inside the container.

## Security

- `~/.claude-devcontainer`, `~/.claude-backups` and the image `devcontainer-rollback:latest`
  contain login tokens and plaintext session transcripts. Never commit, push or share them.
- Everything running in the container, including Claude Code, can read the mounted logins and
  SSH keys. Open only repositories you trust.
- The repos folder path is saved in `~/.config/dotfiles/repos-dir`, not in this repo.

## Tools

| Area | Tools |
|------|-------|
| Azure and IaC | Azure CLI, Terraform, Terragrunt, TFLint, Trivy, Checkov, Ansible |
| Kubernetes | kubectl, kubeadm, Helm, Argo CD CLI, k9s, etcdctl, crictl |
| Development | Claude Code, GitHub CLI, Node.js, Python 3, Neovim, jq, yq, Diagrams |

Versions are not repeated here. They are set in [`.devcontainer/Dockerfile`](.devcontainer/Dockerfile),
and Renovate checks them every Sunday. Exceptions: Azure CLI, Claude Code, Node.js and a few
Python libraries follow their latest release or default version at build time.
Shell aliases are in [`shell/bashrc`](shell/bashrc).

## Repository layout

```
.devcontainer/
  Dockerfile           Image: tools and versions
  devcontainer.json    Mounts, environment, Claude Code and Node.js
  post-create.sh       Runs once after the container is created
scripts/
  dev-shell.sh         The dcs command
  dev-rebuild.sh       Safe rebuild
  repos-dir.sh         Asks for and saves the repos folder
shell/bashrc           Prompt, aliases, completion
renovate.json          Which versions Renovate updates
gitignore              Git ignore rules, not active under this name
```

## License

[MIT](LICENSE)
