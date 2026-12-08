# syntax=docker/dockerfile:1
# check=skip=SecretsUsedInArgOrEnv
# The SecretsUsedInArgOrEnv check gives a false warning. Some version ARG names contain "AUTH".
#
# Do not change versions in this file. Change versions.json, then run:
#   python3 scripts/generate_version_artifacts.py --image-dir ubuntu.24.04
# The script writes the ARG defaults, the LABEL values, versions.image.json and the README list.
#
# Layer structure:
#   * Each version ARG is in the stage that uses it. BuildKit adds each ARG to the cache key
#     of each RUN after it. An ARG at the top of the file causes a full rebuild.
#   * Each pinned tool installs into /out in its own fetch stage. COPY --link copies /out into
#     the final image. These layers do not change when a different layer changes.
#   * The final stage uses RUN only for Ubuntu packages. These layers change only with
#     BASE_IMAGE. They are before all COPY --link layers.

ARG BASE_IMAGE=ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391

# Fetch stages. Only the /out directory of each stage goes into the final image.
FROM ${BASE_IMAGE} AS fetch
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]
RUN apt-get update && \
    apt-get install -y --no-install-recommends binutils ca-certificates curl unzip xz-utils && \
    rm -rf /var/lib/apt/lists/*
# export-debs PKG... copies the files of the installed packages into /out.
# It also writes /var/lib/dpkg/status.d/<pkg>. SBOM scanners such as Trivy and Syft read this file.
COPY --chmod=755 <<"EOF" /usr/local/bin/export-debs
#!/bin/bash
set -euo pipefail
mkdir -p /out/var/lib/dpkg/status.d
for pkg in "$@"; do
    dpkg-query -L "$pkg" | while IFS= read -r path; do
        case "$path" in /usr/share/doc/*|/usr/share/man/*) continue ;; esac
        if [ -L "$path" ] || [ -f "$path" ]; then cp -a --parents "$path" /out; fi
    done
    dpkg-query -s "$pkg" > "/out/var/lib/dpkg/status.d/$pkg"
done
EOF
WORKDIR /tmp/fetch

FROM fetch AS yq
ARG TARGETARCH
ARG YQ_VERSION=4.54.3
RUN curl -fsSL --retry 3 --create-dirs -o /out/usr/bin/yq \
        "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_${TARGETARCH}" && \
    chmod 755 /out/usr/bin/yq

FROM fetch AS ecs-cli
ARG TARGETARCH
ARG ECS_CLI_VERSION=1.21.0
RUN curl -fsSL --retry 3 --create-dirs -o /out/usr/local/bin/ecs-cli \
        "https://amazon-ecs-cli.s3.amazonaws.com/ecs-cli-linux-${TARGETARCH}-v${ECS_CLI_VERSION}" && \
    chmod 755 /out/usr/local/bin/ecs-cli

FROM fetch AS aws-iam-authenticator
ARG TARGETARCH
ARG AWS_IAM_AUTHENTICATOR_VERSION=0.7.14
RUN curl -fsSL --retry 3 --create-dirs -o /out/usr/local/bin/aws-iam-authenticator \
        "https://github.com/kubernetes-sigs/aws-iam-authenticator/releases/download/v${AWS_IAM_AUTHENTICATOR_VERSION}/aws-iam-authenticator_${AWS_IAM_AUTHENTICATOR_VERSION}_linux_${TARGETARCH}" && \
    chmod 755 /out/usr/local/bin/aws-iam-authenticator

FROM fetch AS kubelogin
ARG TARGETARCH
ARG KUBELOGIN_VERSION=0.2.19
RUN curl -fsSL --retry 3 -o kubelogin.zip \
        "https://github.com/Azure/kubelogin/releases/download/v${KUBELOGIN_VERSION}/kubelogin-linux-${TARGETARCH}.zip" && \
    mkdir -p /out/usr/local/bin && \
    unzip -q -j kubelogin.zip "bin/linux_${TARGETARCH}/kubelogin" -d /out/usr/local/bin && \
    strip --strip-all /out/usr/local/bin/kubelogin

FROM fetch AS linkerd
ARG TARGETARCH
ARG LINKERD_VERSION=edge-26.12.1
# The upstream install script uses this location. The final stage sets LINKERD_HOME and PATH.
RUN curl -fsSL --retry 3 --create-dirs -o /out/root/.linkerd2/bin/linkerd \
        "https://github.com/linkerd/linkerd2/releases/download/${LINKERD_VERSION}/linkerd2-cli-${LINKERD_VERSION}-linux-${TARGETARCH}" && \
    chmod 755 /out/root/.linkerd2/bin/linkerd && \
    chmod 700 /out/root

FROM fetch AS octopus-client
ARG OCTOPUS_CLIENT_VERSION=21.6.2652
# Scripts use /Octopus.Client.dll. Do not change this location.
RUN curl -fsSL --retry 3 -o client.nupkg \
        "https://api.nuget.org/v3-flatcontainer/octopus.client/${OCTOPUS_CLIENT_VERSION}/octopus.client.${OCTOPUS_CLIENT_VERSION}.nupkg" && \
    unzip -q -j client.nupkg 'lib/netstandard2.0/*' -d /out

FROM fetch AS powershell
ARG TARGETARCH
ARG POWERSHELL_VERSION=7.6.1
RUN mkdir -p /out/opt/microsoft/powershell/7 /out/usr/bin && \
    curl -fsSL --retry 3 \
        "https://github.com/PowerShell/PowerShell/releases/download/v${POWERSHELL_VERSION}/powershell-${POWERSHELL_VERSION}-linux-${TARGETARCH/amd64/x64}.tar.gz" | \
        tar -xz -C /out/opt/microsoft/powershell/7 && \
    chmod 755 /out/opt/microsoft/powershell/7/pwsh && \
    ln -s /opt/microsoft/powershell/7/pwsh /out/usr/bin/pwsh

# Modules from the PowerShell Gallery are the same for all architectures.
FROM fetch AS psgallery
# PowerShellGet loads en-US culture data. This data is not available without ICU.
RUN apt-get update && \
    apt-get install -y --no-install-recommends libicu74 && \
    rm -rf /var/lib/apt/lists/* && \
    mkdir -p /out/usr/local/share/powershell/Modules
COPY --from=powershell /out/ /
ENV POWERSHELL_TELEMETRY_OPTOUT=1
# save-module.ps1 changes PSGetModuleInfo.xml. Thus, the same module version gives the same bytes:
#   * It sorts the Includes keys. .NET writes hashtable keys in a random order in each process.
#   * It keeps only package data in AdditionalMetadata. Gallery data such as download counts changes.
#   * It removes the /out prefix from InstalledLocation.
# Get-InstalledModule and Update-Module operate correctly after these changes.
COPY <<"EOF" /usr/local/bin/save-module.ps1
param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$path = '/out/usr/local/share/powershell/Modules'
$packageFacts = 'Authors', 'CompanyName', 'copyright', 'created', 'description', 'developmentDependency',
    'DotNetFrameworkVersion', 'FileList', 'GUID', 'IsPrerelease', 'ItemType', 'NormalizedVersion',
    'packageSize', 'PowerShellVersion', 'published', 'releaseNotes', 'requireLicenseAcceptance'
Save-Module -Name $Name -RequiredVersion $Version -Repository PSGallery -Path $path -Force
Get-ChildItem $path -Recurse -Filter PSGetModuleInfo.xml | ForEach-Object {
    $info = Import-Clixml -LiteralPath $_.FullName
    $includes = [ordered]@{}
    foreach ($key in ($info.Includes.Keys | Sort-Object)) { $includes[$key] = $info.Includes[$key] }
    $info.Includes = $includes
    $metadata = [ordered]@{}
    foreach ($prop in ($info.AdditionalMetadata.PSObject.Properties | Where-Object Name -in $packageFacts | Sort-Object Name)) {
        $metadata[$prop.Name] = $prop.Value
    }
    $info.AdditionalMetadata = [pscustomobject]$metadata
    $info.InstalledLocation = $info.InstalledLocation -replace '^/out', ''
    Export-Clixml -LiteralPath $_.FullName -InputObject $info -Depth 10
}
EOF

FROM psgallery AS aws-powershell
ARG AWS_POWERSHELL_VERSION=5.0.207
RUN pwsh -NoLogo -NoProfile -File /usr/local/bin/save-module.ps1 -Name AWSPowerShell.NetCore -Version "${AWS_POWERSHELL_VERSION}"

FROM psgallery AS azure-powershell
ARG AZURE_POWERSHELL_VERSION=15.5.0
RUN pwsh -NoLogo -NoProfile -File /usr/local/bin/save-module.ps1 -Name Az -Version "${AZURE_POWERSHELL_VERSION}"

# Third-party .deb tools. apt installs each package in its fetch stage. Thus, dependencies and
# maintainer scripts operate as in a usual installation. Only the package files, the status.d file
# and the vendor repository configuration go into /out. Layer 1 of the final image contains the
# Ubuntu libraries that azure-cli needs.
# https://learn.microsoft.com/en-us/cli/azure/install-azure-cli-linux?pivots=apt
FROM fetch AS azure-cli
ARG AZURE_CLI_VERSION=2.92.0-1~noble
# The az config command prevents a Bicep warning: https://github.com/Azure/arm-deploy/issues/173
RUN curl -fsSL --retry 3 --create-dirs -o /etc/apt/keyrings/microsoft.asc https://packages.microsoft.com/keys/microsoft.asc && \
    . /etc/os-release && \
    printf 'Types: deb\nURIs: https://packages.microsoft.com/repos/azure-cli/\nSuites: %s\nComponents: main\nSigned-by: /etc/apt/keyrings/microsoft.asc\n' \
        "${VERSION_CODENAME}" > /etc/apt/sources.list.d/azure-cli.sources && \
    apt-get update && \
    apt-get install -y --no-install-recommends azure-cli=${AZURE_CLI_VERSION} && \
    export-debs azure-cli && \
    cp -a --parents /etc/apt/keyrings/microsoft.asc /etc/apt/sources.list.d/azure-cli.sources /out && \
    az config set bicep.use_binary_from_path=false --only-show-errors && \
    install -d -m 700 /out/root && install -d -m 755 /out/root/.azure && \
    install -m 600 /root/.azure/config /out/root/.azure/config

# https://cloud.google.com/sdk/docs/install-sdk#deb
FROM fetch AS google-cloud-cli
ARG GOOGLE_CLOUD_CLI_VERSION=592.0.0-0
ARG GOOGLE_CLOUD_GKE_AUTH_PLUGIN_VERSION=592.0.0-0
# PYTHONHASHSEED=0 makes the .pyc files from the postinst the same in each build.
RUN export PYTHONHASHSEED=0 && \
    curl -fsSL --retry 3 --create-dirs -o /usr/share/keyrings/cloud.google.asc https://packages.cloud.google.com/apt/doc/apt-key.gpg && \
    echo "deb [signed-by=/usr/share/keyrings/cloud.google.asc] https://packages.cloud.google.com/apt cloud-sdk main" > /etc/apt/sources.list.d/google-cloud-sdk.list && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        google-cloud-cli=${GOOGLE_CLOUD_CLI_VERSION} \
        google-cloud-cli-gke-gcloud-auth-plugin=${GOOGLE_CLOUD_GKE_AUTH_PLUGIN_VERSION} && \
    export-debs google-cloud-cli google-cloud-cli-gke-gcloud-auth-plugin && \
    cp -a --parents /usr/lib/google-cloud-sdk /usr/share/keyrings/cloud.google.asc /etc/apt/sources.list.d/google-cloud-sdk.list /out

FROM fetch AS octopus-cli
ARG TARGETARCH
ARG OCTOPUS_CLI_VERSION=2.21.0
RUN mkdir -p /out/usr/bin && \
    curl -fsSL --retry 3 \
        "https://github.com/OctopusDeploy/cli/releases/download/v${OCTOPUS_CLI_VERSION}/octopus_${OCTOPUS_CLI_VERSION}_linux_${TARGETARCH}.tar.gz" | \
        tar -xz -C /out/usr/bin octopus

FROM fetch AS eksctl
ARG TARGETARCH
ARG EKSCTL_VERSION=0.226.0
RUN mkdir -p /out/usr/local/bin && \
    curl -fsSL --retry 3 \
        "https://github.com/eksctl-io/eksctl/releases/download/v${EKSCTL_VERSION}/eksctl_Linux_${TARGETARCH}.tar.gz" | \
        tar -xz -C /out/usr/local/bin eksctl

FROM fetch AS terraform
ARG TARGETARCH
ARG TERRAFORM_VERSION=1.15.8
RUN curl -fsSL --retry 3 -o terraform.zip \
        "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${TARGETARCH}.zip" && \
    mkdir -p /out/usr/local/bin && \
    unzip -q terraform.zip terraform -d /out/usr/local/bin

# The NodeSource .deb gives package data for the SBOM. Trivy cannot identify a node binary
# without package data.
# https://github.com/nodesource/distributions
FROM fetch AS nodejs
ARG NODEJS_VERSION=24.22.1
RUN curl -fsSL --retry 3 --create-dirs -o /usr/share/keyrings/nodesource.asc https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key && \
    printf 'Types: deb\nURIs: https://deb.nodesource.com/node_%s.x\nSuites: nodistro\nComponents: main\nSigned-By: /usr/share/keyrings/nodesource.asc\n' \
        "${NODEJS_VERSION%%.*}" > /etc/apt/sources.list.d/nodesource.sources && \
    apt-get update && \
    apt-get install -y --no-install-recommends nodejs=${NODEJS_VERSION}-1nodesource1 && \
    export-debs nodejs && \
    cp -a --parents /usr/bin/nodejs /etc/alternatives/nodejs /var/lib/dpkg/alternatives/nodejs \
        /usr/share/keyrings/nodesource.asc /etc/apt/sources.list.d/nodesource.sources /out

FROM fetch AS aws-cli
ARG TARGETARCH
ARG AWS_CLI_VERSION=2.39.6
RUN arch=${TARGETARCH/amd64/x86_64} && \
    curl -fsSL --retry 3 -o awscliv2.zip \
        "https://awscli.amazonaws.com/awscli-exe-linux-${arch/arm64/aarch64}-${AWS_CLI_VERSION}.zip" && \
    unzip -q awscliv2.zip && \
    ./aws/install --install-dir /usr/local/aws-cli --bin-dir /usr/local/bin && \
    mkdir -p /out/usr/local/bin && \
    cp -a /usr/local/aws-cli /out/usr/local/ && \
    cp -a /usr/local/bin/aws /usr/local/bin/aws_completer /out/usr/local/bin/

FROM fetch AS istio
ARG TARGETARCH
ARG ISTIO_VERSION=1.29.2
RUN mkdir -p /out/usr/local/bin && \
    curl -fsSL --retry 3 \
        "https://github.com/istio/istio/releases/download/${ISTIO_VERSION}/istioctl-${ISTIO_VERSION}-linux-${TARGETARCH}.tar.gz" | \
        tar -xz -C /out/usr/local/bin istioctl

FROM fetch AS argocd
ARG TARGETARCH
ARG ARGOCD_VERSION=3.3.9
RUN curl -fsSL --retry 3 --create-dirs -o /out/usr/local/bin/argocd \
        "https://github.com/argoproj/argo-cd/releases/download/v${ARGOCD_VERSION}/argocd-linux-${TARGETARCH}" && \
    strip --strip-all /out/usr/local/bin/argocd && \
    chmod 555 /out/usr/local/bin/argocd

FROM fetch AS helm
ARG TARGETARCH
ARG HELM_VERSION=3.21.3
RUN mkdir -p /out/usr/local/bin && \
    curl -fsSL --retry 3 "https://get.helm.sh/helm-v${HELM_VERSION}-linux-${TARGETARCH}.tar.gz" | \
        tar -xz --strip-components=1 -C /out/usr/local/bin "linux-${TARGETARCH}/helm"

FROM fetch AS kubectl
ARG TARGETARCH
ARG KUBECTL_VERSION=1.36.7
RUN curl -fsSL --retry 3 --create-dirs -o /out/usr/local/bin/kubectl \
        "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/${TARGETARCH}/kubectl" && \
    chmod 755 /out/usr/local/bin/kubectl

# Final image.
FROM ${BASE_IMAGE}
ENV DEBIAN_FRONTEND=noninteractive

# 1. Ubuntu packages. These change only with BASE_IMAGE.
#    Line 1: .NET dependencies for self-contained apps such as Calamari and pwsh. Do not remove
#    these packages. Other packages do not always install them.
#    https://learn.microsoft.com/en-us/dotnet/core/install/linux-ubuntu-install?pivots=os-linux-ubuntu-2404#dependencies
#    Line 2: The libraries that azure-cli needs.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates libc6 libgcc-s1 libgssapi-krb5-2 libicu74 libssl3t64 libstdc++6 tzdata zlib1g \
        libbz2-1.0 libffi8 libuuid1 \
        apt-transport-https apt-utils curl gnupg groff iputils-ping software-properties-common unzip wget && \
    apt-get install -y augeas-tools git jq openssh-client rsync xxd && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# 2. .NET SDK from the Ubuntu archive. The ARG sets the release line. A BASE_IMAGE change gets
#    the latest patch release.
#    https://learn.microsoft.com/en-us/dotnet/core/install/linux-ubuntu-install
ARG DOTNET_SDK_VERSION=10.0
RUN printf 'Package: dotnet* aspnet* netstandard*\nPin: origin "packages.microsoft.com"\nPin-Priority: -10\n' > /etc/apt/preferences && \
    echo "export DOTNET_CLI_TELEMETRY_OPTOUT=1" > /etc/profile.d/set-dotnet-env-vars.sh && \
    apt-get update && \
    apt-get install -y dotnet-sdk-${DOTNET_SDK_VERSION} && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
LABEL com.octopus.workers.dotnet-sdk.version="10.0"

# 3. JDK, Maven and Gradle from the Ubuntu archive.
ARG JAVA_JDK_VERSION=21
RUN apt-get update && \
    apt-get install -y --no-install-recommends openjdk-${JAVA_JDK_VERSION}-jdk-headless maven gradle && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
LABEL com.octopus.workers.java-jdk.version="21"

# 4. Python from the deadsnakes PPA.
#    https://launchpad.net/~deadsnakes/+archive/ubuntu/ppa
ARG PYTHON_VERSION=3.14
RUN add-apt-repository -y ppa:deadsnakes/ppa && \
    apt-get update && \
    apt-get install -y --no-install-recommends python${PYTHON_VERSION} python${PYTHON_VERSION}-venv python${PYTHON_VERSION}-dev && \
    python${PYTHON_VERSION} -m ensurepip --upgrade && \
    python${PYTHON_VERSION} -m pip install --no-cache-dir --break-system-packages pycryptodome && \
    update-alternatives --install /usr/bin/python3 python3 /usr/bin/python${PYTHON_VERSION} 1 && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
LABEL com.octopus.workers.python.version="3.14"

# 5. Pinned tools. Each tool has its own layer. Each --link layer is independent. Thus, the order
#    does not change the BuildKit cache. Some clients identify a layer by its parent layers.
#    For these clients, the tools that change less often are first.
#    The LABEL after each COPY shows the tool and version of that layer in the image history
#    and on Docker Hub.
COPY --link --from=yq /out/ /
LABEL com.octopus.workers.yq.version="4.54.3"
COPY --link --from=ecs-cli /out/ /
LABEL com.octopus.workers.ecs-cli.version="1.21.0"
COPY --link --from=aws-iam-authenticator /out/ /
LABEL com.octopus.workers.aws-iam-authenticator.version="0.7.14"
COPY --link --from=kubelogin /out/ /
LABEL com.octopus.workers.kubelogin.version="0.2.19"
COPY --link --from=linkerd /out/ /
LABEL com.octopus.workers.linkerd.version="edge-26.12.1"
COPY --link --from=octopus-client /out/ /
LABEL com.octopus.workers.octopus-client.version="21.6.2652"
COPY --link --from=powershell /out/ /
LABEL com.octopus.workers.powershell.version="7.6.1"
COPY --link --from=aws-powershell /out/ /
LABEL com.octopus.workers.aws-powershell.version="5.0.207"
COPY --link --from=azure-powershell /out/ /
LABEL com.octopus.workers.azure-powershell.version="15.5.0"
COPY --link --from=azure-cli /out/ /
LABEL com.octopus.workers.azure-cli.version="2.92.0-1~noble"
COPY --link --from=google-cloud-cli /out/ /
LABEL com.octopus.workers.google-cloud-cli.version="592.0.0-0"
LABEL com.octopus.workers.google-cloud-gke-auth-plugin.version="592.0.0-0"
COPY --link --from=aws-cli /out/ /
LABEL com.octopus.workers.aws-cli.version="2.39.6"
COPY --link --from=octopus-cli /out/ /
LABEL com.octopus.workers.octopus-cli.version="2.21.0"
COPY --link --from=eksctl /out/ /
LABEL com.octopus.workers.eksctl.version="0.226.0"
COPY --link --from=terraform /out/ /
LABEL com.octopus.workers.terraform.version="1.15.8"
COPY --link --from=nodejs /out/ /
LABEL com.octopus.workers.nodejs.version="24.22.1"
COPY --link --from=istio /out/ /
LABEL com.octopus.workers.istio.version="1.29.2"
COPY --link --from=argocd /out/ /
LABEL com.octopus.workers.argocd.version="3.3.9"
COPY --link --from=helm /out/ /
LABEL com.octopus.workers.helm.version="3.21.3"
COPY --link --from=kubectl /out/ /
LABEL com.octopus.workers.kubectl.version="1.36.7"

ENV LINKERD_HOME=/root/.linkerd2
ENV PATH="${LINKERD_HOME}/bin:${PATH}"

# The generator writes versions.image.json. Do not change that file.
COPY versions.image.json /opt/worker-tools/versions.json
