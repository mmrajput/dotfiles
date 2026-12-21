# Infrastructure DevContainer
# Base: Ubuntu 24.04 LTS
# Purpose: Isolated CLI environment for Azure and Kubernetes infrastructure
# User: same name as the host login, passed in by devcontainer.json ("dev" if built without it)

FROM ubuntu:24.04

# Build arguments
ARG USERNAME=dev
ARG USER_UID=1000
ARG USER_GID=1000

# Tool versions - Pinned for reproducibility
# CKA exam targets Kubernetes 1.31, kubectl must match
ARG KUBECTL_VERSION=1.31.4
ARG K9S_VERSION=0.32.7
ARG HELM_VERSION=3.16.3
ARG ARGOCD_VERSION=2.13.2
ARG ETCD_VERSION=3.5.17
ARG CRICTL_VERSION=1.31.1
ARG YQ_VERSION=4.44.6
ARG DIAGRAMS_VERSION=0.24.4

# Azure / IaC tool versions
ARG TERRAFORM_VERSION=1.17.3
ARG TERRAGRUNT_VERSION=0.67.6
ARG TFLINT_VERSION=0.51.1
ARG TRIVY_VERSION=0.77.0
ARG GH_VERSION=2.50.0

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Europe/Berlin

# Install system dependencies
RUN apt-get update && apt-get install -y \
    # Essential tools
    curl \
    wget \
    git \
    vim \
    nano \
    unzip \
    tar \
    gzip \
    tree \
    ca-certificates \
    gnupg \
    lsb-release \
    apt-transport-https \
    # Network tools
    iputils-ping \
    dnsutils \
    netcat-openbsd \
    traceroute \
    # Build tools (for some CLI compilations)
    build-essential \
    # Python for Ansible
    python3 \
    python3-pip \
    python3-venv \
    # JSON/YAML processing
    jq \
    # Graphviz (required by diagrams for architecture diagram rendering)
    graphviz \
    # SSH client
    openssh-client \
    # Additional utilities
    bash-completion \
    sudo \
    && rm -rf /var/lib/apt/lists/*

# Install Azure CLI via Microsoft apt repo
RUN curl -sLS https://packages.microsoft.com/keys/microsoft.asc \
        | gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg \
    && chmod go+r /etc/apt/keyrings/microsoft.gpg \
    && echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/azure-cli/ $(lsb_release -cs) main" \
        > /etc/apt/sources.list.d/azure-cli.list \
    && apt-get update \
    && apt-get install -y azure-cli \
    && rm -rf /var/lib/apt/lists/*

# Install GitHub CLI
RUN curl -LO "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz" \
    && tar -xzf gh_${GH_VERSION}_linux_amd64.tar.gz \
    && install -o root -g root -m 0755 gh_${GH_VERSION}_linux_amd64/bin/gh /usr/local/bin/gh \
    && rm -rf gh_${GH_VERSION}_linux_amd64.tar.gz gh_${GH_VERSION}_linux_amd64

# Create user with sudo privileges
# Ubuntu 24.04 pre-creates ubuntu:ubuntu (1000:1000), so we handle conflicts
RUN set -e; \
    if id ubuntu >/dev/null 2>&1; then \
        userdel -r ubuntu 2>/dev/null || true; \
    fi; \
    if getent group 1000 >/dev/null 2>&1; then \
        GROUP_TO_DELETE=$(getent group 1000 | cut -d: -f1); \
        groupdel $GROUP_TO_DELETE 2>/dev/null || true; \
    fi; \
    groupadd --gid ${USER_GID} ${USERNAME}; \
    useradd --uid ${USER_UID} --gid ${USER_GID} -m ${USERNAME} -s /bin/bash; \
    echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Install kubectl v1.31.4 (CKA exam version)
RUN curl -LO "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
    && curl -LO "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256" \
    && echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check \
    && install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl \
    && rm kubectl kubectl.sha256

# Install kubeadm v1.31.4 (cluster operations)
RUN curl -LO "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubeadm" \
    && curl -LO "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubeadm.sha256" \
    && echo "$(cat kubeadm.sha256)  kubeadm" | sha256sum --check \
    && install -o root -g root -m 0755 kubeadm /usr/local/bin/kubeadm \
    && rm kubeadm kubeadm.sha256

# Install k9s (TUI for Kubernetes)
RUN curl -LO "https://github.com/derailed/k9s/releases/download/v${K9S_VERSION}/k9s_linux_amd64.tar.gz" \
    && tar -xzf k9s_linux_amd64.tar.gz \
    && install -o root -g root -m 0755 k9s /usr/local/bin/k9s \
    && rm k9s k9s_linux_amd64.tar.gz LICENSE README.md

# Install Helm
RUN curl -LO "https://get.helm.sh/helm-v${HELM_VERSION}-linux-amd64.tar.gz" \
    && tar -xzf helm-v${HELM_VERSION}-linux-amd64.tar.gz \
    && install -o root -g root -m 0755 linux-amd64/helm /usr/local/bin/helm \
    && rm -rf helm-v${HELM_VERSION}-linux-amd64.tar.gz linux-amd64

# Install ArgoCD CLI
RUN curl -sSL -o /usr/local/bin/argocd "https://github.com/argoproj/argo-cd/releases/download/v${ARGOCD_VERSION}/argocd-linux-amd64" \
    && chmod +x /usr/local/bin/argocd

# Install etcdctl (CKA exam requirement)
RUN curl -LO "https://github.com/etcd-io/etcd/releases/download/v${ETCD_VERSION}/etcd-v${ETCD_VERSION}-linux-amd64.tar.gz" \
    && tar -xzf etcd-v${ETCD_VERSION}-linux-amd64.tar.gz \
    && install -o root -g root -m 0755 etcd-v${ETCD_VERSION}-linux-amd64/etcdctl /usr/local/bin/etcdctl \
    && rm -rf etcd-v${ETCD_VERSION}-linux-amd64.tar.gz etcd-v${ETCD_VERSION}-linux-amd64

# Install crictl (container runtime CLI - CKA exam requirement)
RUN curl -LO "https://github.com/kubernetes-sigs/cri-tools/releases/download/v${CRICTL_VERSION}/crictl-v${CRICTL_VERSION}-linux-amd64.tar.gz" \
    && tar -xzf crictl-v${CRICTL_VERSION}-linux-amd64.tar.gz \
    && install -o root -g root -m 0755 crictl /usr/local/bin/crictl \
    && rm crictl crictl-v${CRICTL_VERSION}-linux-amd64.tar.gz

# Install yq (YAML processor)
RUN curl -LO "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_amd64" \
    && install -o root -g root -m 0755 yq_linux_amd64 /usr/local/bin/yq \
    && rm yq_linux_amd64

# Install Terraform
RUN curl -LO "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" \
    && unzip terraform_${TERRAFORM_VERSION}_linux_amd64.zip \
    && install -o root -g root -m 0755 terraform /usr/local/bin/terraform \
    && rm terraform terraform_${TERRAFORM_VERSION}_linux_amd64.zip

# Install Terragrunt
RUN curl -LO "https://github.com/gruntwork-io/terragrunt/releases/download/v${TERRAGRUNT_VERSION}/terragrunt_linux_amd64" \
    && install -o root -g root -m 0755 terragrunt_linux_amd64 /usr/local/bin/terragrunt \
    && rm terragrunt_linux_amd64

# Install tflint
RUN curl -LO "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_amd64.zip" \
    && unzip tflint_linux_amd64.zip \
    && install -o root -g root -m 0755 tflint /usr/local/bin/tflint \
    && rm tflint tflint_linux_amd64.zip

# Install Trivy (IaC + container security scanner)
RUN curl -LO "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz" \
    && tar -xzf trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz \
    && install -o root -g root -m 0755 trivy /usr/local/bin/trivy \
    && rm -rf trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz contrib LICENSE README.md

# Install Ansible via pip (latest 2.x stable)
RUN pip3 install --no-cache-dir --break-system-packages \
    ansible==10.7.0 \
    ansible-core==2.17.7 \
    kubernetes \
    jmespath \
    checkov==3.2.0

# Install Diagrams (architecture-as-code for portfolio diagrams)
RUN pip3 install --no-cache-dir --break-system-packages \
    diagrams==${DIAGRAMS_VERSION}

# Install Neovim (latest stable)
ARG NEOVIM_VERSION=0.12.1
RUN curl -fL "https://github.com/neovim/neovim/releases/download/v${NEOVIM_VERSION}/nvim-linux-x86_64.tar.gz" \
    -o nvim-linux-x86_64.tar.gz \
    && tar -xzf nvim-linux-x86_64.tar.gz \
    && install -o root -g root -m 0755 nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim \
    && rm -rf nvim-linux-x86_64.tar.gz nvim-linux-x86_64

# Enable bash completions
RUN kubectl completion bash > /etc/bash_completion.d/kubectl \
    && gh completion -s bash > /etc/bash_completion.d/gh

# Switch to user
USER ${USERNAME}
WORKDIR /home/${USERNAME}

# Create .devcontainer directory for post-create script
RUN mkdir -p /home/${USERNAME}/.devcontainer

# Copy post-create script
# Note: paths are relative to repo root (build context set to ".." in devcontainer.json)
COPY --chown=${USERNAME}:${USERNAME} .devcontainer/post-create.sh /home/${USERNAME}/.devcontainer/post-create.sh
RUN chmod +x /home/${USERNAME}/.devcontainer/post-create.sh

# Copy shell config into image — sourced via ~/.bash_profile on login shell entry
COPY --chown=${USERNAME}:${USERNAME} shell/bashrc /home/${USERNAME}/.bashrc_devcontainer
RUN echo '[[ -f ~/.bashrc_devcontainer ]] && source ~/.bashrc_devcontainer' >> ~/.bashrc \
    && echo '[[ -f ~/.bashrc ]] && source ~/.bashrc' >> ~/.bash_profile

# Land in /workspaces — all repos are mounted here
WORKDIR /workspaces

# Login shell so ~/.bash_profile → ~/.bashrc → prompt is sourced automatically
CMD ["bash", "-l"]
