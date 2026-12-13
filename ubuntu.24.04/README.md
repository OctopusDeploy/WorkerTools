# Ubuntu WorkerTools - Noble

> Please note that we update this document periodically to match the latest version on DockerHub which is publicly available.
> This does not necessarily match the content of Dockerfiles in this repository, as they may contain changes that are not released yet.

## Image Name

`octopusdeploy/worker-tools`

## Tags
Arm64
- `6.6.2-ubuntu.24.04-arm64`
- `6.6-ubuntu.24.04-arm64`
- `6-ubuntu.24.04-arm64`
- `ubuntu.24.04-arm64`

AMD64 
- `6.6.2-ubuntu.24.04-amd64`
- `6.6-ubuntu.24.04-amd64`
- `6-ubuntu.24.04-amd64`
- `ubuntu.24.04-amd64`

MultiArch
- `6.6.2-ubuntu.24.04`
- `6.6-ubuntu.24.04`
- `6-ubuntu.24.04`
- `ubuntu.24.04`

## Base Image

`ubuntu:24.04`


## Installed Software

Every pinned version is also available from the image itself, as labels (`docker inspect --format '{{json .Config.Labels}}' octopusdeploy/worker-tools:ubuntu.24.04`) and as `/opt/worker-tools/versions.json` inside the container. Tools listed as a distro package are updated whenever the Ubuntu base image is refreshed.

<!-- BEGIN GENERATED VERSION TABLE -->
- .NET runtime dependencies for self-contained apps (Calamari) (distro package, updated with the base image)
- .NET SDK 10.0
- Argo CD CLI 3.3.9
- augeas-tools (distro package, updated with the base image)
- AWS CLI 2.39.6
- AWS IAM Authenticator 0.7.14
- AWS PowerShell 5.0.207
- Azure CLI 2.92.0-1~noble
- Azure PowerShell 15.5.0
- curl (distro package, updated with the base image)
- ECS CLI 1.21.0
- eksctl 0.226.0
- git (distro package, updated with the base image)
- Google Cloud CLI 592.0.0-0
- Google Cloud GKE auth plugin 592.0.0-0
- Gradle (distro package, updated with the base image)
- Helm 3.21.3
- Istio CLI 1.29.2
- Java JDK 21
- jq (distro package, updated with the base image)
- kubectl 1.36.7
- kubelogin 0.2.19
- Linkerd CLI edge-26.12.1
- Maven (distro package, updated with the base image)
- Node.js 24.22.1
- npm (bundled with Node.js) (distro package, updated with the base image)
- Octopus CLI 2.21.0
- Octopus Client 21.6.2652
- openssh-client (distro package, updated with the base image)
- pip (Python 3) (distro package, updated with the base image)
- PowerShell 7.6.1
- Python 3 3.14
- rsync (distro package, updated with the base image)
- Terraform 1.15.8
- unzip (distro package, updated with the base image)
- wget (distro package, updated with the base image)
- xxd (distro package, updated with the base image)
- yq 4.54.3
<!-- END GENERATED VERSION TABLE -->
