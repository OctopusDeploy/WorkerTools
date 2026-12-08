# Windows WorkerTools

> Please note that we update this document periodically to match the latest version on DockerHub which is publicly available.
> This does not necessarily match the content of Dockerfiles in this repository, as they may contain changes that are not released yet.

## Image Name

`octopusdeploy/worker-tools`

## Tags

- `6.6.1-windows.ltsc2025`
- `6.6-windows.ltsc2025`
- `6-windows.ltsc2025`
- `windows.ltsc2025`

## Digest

`<populated after first publish>`

## Base Image

`mcr.microsoft.com/dotnet/sdk:10.0.300-windowsservercore-ltsc2025`

## Installed Software

Every pinned version is also available from the image itself, as labels (`docker inspect --format '{{json .Config.Labels}}' octopusdeploy/worker-tools:windows.ltsc2025`) and as `C:\ProgramData\worker-tools\versions.json` inside the container.

<!-- BEGIN GENERATED VERSION TABLE -->
- .NET Framework 4.8.1 (from the base image)
- .NET Runtime 8.0.27
- .NET SDK (from the base image)
- 7-Zip 26.0.0
- Argo CD CLI 3.4.2
- AWS CLI 2.39.6
- AWS IAM Authenticator 0.7.17
- AWS PowerShell 5.0.218
- Azure CLI 2.92.0
- Azure PowerShell 15.6.1
- Chocolatey 2.7.2
- eksctl 0.226.0
- Git 2.54.0
- Google Cloud CLI 592.0.0
- Google Cloud GKE auth plugin (installed with the Google Cloud CLI)
- Helm 3.21.3
- Java JDK 25.0.0.1
- kubectl 1.36.1
- kubectl 1.32 (C:\kubectl) 1.32.12
- kubectl 1.33 (C:\kubectl) 1.33.8
- kubectl 1.34 (C:\kubectl) 1.34.4
- kubectl 1.35 (C:\kubectl) 1.35.1
- kubelogin 0.2.18
- Node.js 24.22.1
- npm (bundled with Node.js)
- NuGet CLI 7.6.0
- Octopus CLI 2.21.1
- Octopus CLI (legacy, octo) 9.1.7
- Octopus Client 21.12.2734
- pip 26.1.2
- PowerShell (from the base image)
- Python 3.14.5
- scriptcs 0.17.1
- Terraform 1.15.8
- Windows PowerShell (from the base image)
<!-- END GENERATED VERSION TABLE -->
