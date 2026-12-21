# dotfiles

Personal developer environment for cloud and homelab infrastructure management.
Provides a reproducible, containerised CLI environment — clone this repo on any machine, set credentials locally, and start working.

## Structure

```
dotfiles/
├── .devcontainer/
│   ├── Dockerfile          # Container image definition
│   ├── devcontainer.json   # Mounts, network, env config
│   └── post-create.sh      # Runs once after container creation
├── shell/
│   └── bashrc              # Shell config: prompt, aliases, kubectl completion
├── scripts/
│   ├── dev-shell.sh        # Entry point: start container + open login shell
│   ├── dev-rebuild.sh      # Safe rebuild: keeps Claude Code sessions and memory
│   └── repos-dir.sh        # Asks once per machine for the repos folder
└── README.md
```

## Tools included

### Azure / IaC

| Tool | Version | Purpose |
|------|---------|---------|
| azure-cli | latest (apt) | Azure control plane |
| terraform | 1.17.3 | IaC runtime (used by Terragrunt) |
| terragrunt | 0.67.6 | IaC orchestration layer |
| tflint | 0.51.1 | Terraform linter |
| trivy | 0.52.0 | IaC + container security scanner |
| checkov | 3.2.0 | IaC policy scanner |
| gh | 2.50.0 | GitHub CLI (PR workflow) |

### Kubernetes

| Tool | Version | Purpose |
|------|---------|---------|
| kubectl | 1.31.4 | Kubernetes CLI (CKA exam version) |
| kubeadm | 1.31.4 | Cluster bootstrap |
| helm | 3.16.3 | Kubernetes package manager |
| argocd | 2.13.2 | GitOps CLI |
| etcdctl | 3.5.17 | etcd CLI (CKA exam requirement) |
| crictl | 1.31.1 | Container runtime CLI (CKA exam requirement) |
| k9s | 0.32.7 | Kubernetes TUI |

### General

| Tool | Version | Purpose |
|------|---------|---------|
| yq | 4.44.6 | YAML processor |
| ansible | 10.7.0 | Infrastructure automation |
| diagrams | 0.24.4 | Architecture-as-code |

## Setup

### Prerequisites

- WSL2 (Ubuntu)
- Docker Desktop with WSL2 backend
- devcontainer CLI: `npm install -g @devcontainers/cli`

### First-time setup

```bash
git clone git@github.com:mmrajput/dotfiles.git ~/dotfiles
echo 'alias dcs="bash ~/dotfiles/scripts/dev-shell.sh"' >> ~/.bashrc
source ~/.bashrc
dcs
```

The first `dcs` asks which folder holds your cloned repos and saves the answer on this
machine only. Missing credential folders (`~/.azure`, `~/.kube`, `~/.ssh`, `~/.config`)
are created before the container starts.

### Credential setup (once per machine, inside the container)

```bash
az login          # Azure — opens browser auth flow
gh auth login     # GitHub — follow interactive prompts
```

Credentials are stored on the WSL host (`~/.azure`, `~/.config/gh`) and mounted read-write into the container. They are never stored in this repo.

## Usage

```bash
# Start container and open shell
dcs

# All repos are available at /workspaces
cd /workspaces/kubernetes-single-cluster
cd /workspaces/another-repo
```

## Rebuilding the image

Always rebuild with the script, from a WSL terminal:

```bash
bash ~/dotfiles/scripts/dev-rebuild.sh
```

Do not use "Rebuild Container" in VS Code or `docker rm`: they skip the backup and the snapshot.

| Data | Host location | Survives a rebuild |
|------|---------------|--------------------|
| Claude Code sessions, memory, settings, login | `~/.claude-devcontainer` | Yes, bind mount |
| Azure, GitHub and tool configuration | `~/.azure`, `~/.config` | Yes, bind mount |
| Repositories | the folder you chose at first start | Yes, bind mount |
| Anything else in the container home or installed by hand | none | No, add it to the Dockerfile |

The script keeps the last 10 backups in `~/.claude-backups` and the previous container
as the image `devcontainer-rollback:latest`. All three locations hold login tokens and
plaintext transcripts: never commit or share them.

## Repos folder

The folder you chose is bind-mounted to `/workspaces`. New repos appear there without a rebuild.
The path is saved in `~/.config/dotfiles/repos-dir`, never in this repo.

| Machine | Example |
|---------|---------|
| New laptop | `~/repos` (default, on the faster WSL filesystem) |
| Repos on a Windows drive | `/mnt/d/repos` |

To change it:

```bash
dcs --repos ~/company-repos
bash ~/dotfiles/scripts/dev-rebuild.sh
```
