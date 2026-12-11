# escape=`

# Versions are generated. Edit versions.json, then run:
#   python3 scripts/generate_version_artifacts.py --image-dir windows.ltsc2025
#
# Each tool installs in its own fetch stage, with its ARG in that stage. Export-Changes copies the
# new and changed files to C:\out and records environment changes; the final stage copies each
# C:\out and apply-env.ps1 applies the environment changes. Final stage order sets the download
# cost of a release (see there).
#
# The classic builder passes RUN text to powershell.exe as one command line, which strips double
# quotes. Use only single quotes in RUN instructions.

ARG BASE_IMAGE=mcr.microsoft.com/dotnet/sdk:10.0.300-windowsservercore-ltsc2025@sha256:f4e5c4a1222197f4ed3ea3f069db87d9251b91589616210aa468e31edef7b12c

# Chocolatey, its extensions and the NuGet provider. Some packages (e.g. scriptcs) need the extensions.
FROM ${BASE_IMAGE} AS chocolatey
SHELL ["powershell", "-Command"]
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1
ARG CHOCOLATEY_VERSION=2.7.2
RUN $ProgressPreference = 'SilentlyContinue'; `
    $Env:chocolateyVersion = $Env:CHOCOLATEY_VERSION; `
    Set-ExecutionPolicy Bypass -Scope Process -Force; `
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; `
    iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1')); `
    wevtutil sl Microsoft-Windows-PowerShell/Operational /e:false; if ($LASTEXITCODE) { exit $LASTEXITCODE }; `
    Get-ScheduledTask -TaskPath '\Microsoft\Windows\.NET Framework\' -ErrorAction Stop | Disable-ScheduledTask -ErrorAction Stop | Out-Null; `
    choco install chocolatey-compatibility.extension --version 1.0.0 -y --no-progress; if ($LASTEXITCODE) { exit $LASTEXITCODE }; `
    choco install chocolatey-core.extension --version 1.4.0 -y --no-progress; if ($LASTEXITCODE) { exit $LASTEXITCODE }; `
    Remove-Item -Recurse -Force "$env:TEMP\chocolatey", "$env:ChocolateyInstall\logs\*" -ErrorAction Ignore; `
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
LABEL com.octopus.workers.chocolatey.version="2.7.2"
COPY scripts\apply-env.ps1 C:\ProgramData\worker-tools\apply-env.ps1

FROM chocolatey AS fetch
COPY scripts\choco-install.ps1 scripts\export-changes.ps1 C:\build\

FROM fetch AS scriptcs
ARG SCRIPTCS_VERSION=0.17.1
RUN . C:\build\export-changes.ps1; Export-Changes scriptcs { `
        C:\build\choco-install.ps1 scriptcs $Env:SCRIPTCS_VERSION; Assert-LastExitCode `
    }

FROM fetch AS seven-zip
ARG SEVEN_ZIP_VERSION=26.0.0
RUN . C:\build\export-changes.ps1; Export-Changes seven-zip { `
        C:\build\choco-install.ps1 7zip $Env:SEVEN_ZIP_VERSION; Assert-LastExitCode `
    }

FROM fetch AS java-jdk
ARG JAVA_JDK_VERSION=25.0.0.1
RUN . C:\build\export-changes.ps1; Export-Changes java-jdk { `
        C:\build\choco-install.ps1 openjdk $Env:JAVA_JDK_VERSION -AllowEmptyChecksums; Assert-LastExitCode; `
        Remove-Item -Recurse -Force 'C:\Program Files\OpenJDK\jdk-*\lib\src.zip', 'C:\Program Files\OpenJDK\jdk-*\jmods' `
    }

FROM fetch AS python
ARG PYTHON_VERSION=3.14.5
ARG PIP_VERSION=26.1.2
RUN . C:\build\export-changes.ps1; Export-Changes python { `
        C:\build\choco-install.ps1 python3 $Env:PYTHON_VERSION; Assert-LastExitCode; `
        Remove-Item -Recurse -Force C:\Python3*\Doc, C:\Python3*\Lib\test; `
        & (Get-Item C:\Python3*\python.exe).FullName -m pip install --no-cache-dir --upgrade pip==$Env:PIP_VERSION; Assert-LastExitCode `
    }

# The base image has MinGit on the PATH; this Git goes first so "git" is the pinned version.
FROM fetch AS git
ARG GIT_VERSION=2.54.0
RUN . C:\build\export-changes.ps1; Export-Changes git { `
        C:\build\choco-install.ps1 git.install $Env:GIT_VERSION; Assert-LastExitCode; `
        Remove-Item -Recurse -Force 'C:\Program Files\Git\mingw64\share\doc'; `
        $path = [Environment]::GetEnvironmentVariable('Path', 'Machine') -split ';' | Where-Object { $_ -and $_ -ne 'C:\Program Files\Git\cmd' }; `
        [Environment]::SetEnvironmentVariable('Path', ((@('C:\Program Files\Git\cmd') + $path) -join ';'), 'Machine') `
    }

# The .NET 8 runtime goes next to the .NET 10 SDK of the base image.
FROM fetch AS dotnet-runtime
ARG DOTNET_RUNTIME_VERSION=8.0.27
RUN . C:\build\export-changes.ps1; Export-Changes dotnet-runtime { `
        Invoke-WebRequest 'https://dotnet.microsoft.com/download/dotnet/scripts/v1/dotnet-install.ps1' -OutFile C:\build\dotnet-install.ps1; `
        C:\build\dotnet-install.ps1 -Version $Env:DOTNET_RUNTIME_VERSION -Runtime dotnet -InstallDir 'C:\Program Files\dotnet'; Assert-LastExitCode `
    }

FROM fetch AS nuget-cli
ARG NUGET_CLI_VERSION=7.6.0
RUN . C:\build\export-changes.ps1; Export-Changes nuget-cli { `
        C:\build\choco-install.ps1 nuget.commandline $Env:NUGET_CLI_VERSION; Assert-LastExitCode `
    }

FROM fetch AS octopus-cli-legacy
ARG OCTOPUS_CLI_LEGACY_VERSION=9.1.7
RUN . C:\build\export-changes.ps1; Export-Changes octopus-cli-legacy { `
        C:\build\choco-install.ps1 octopustools $Env:OCTOPUS_CLI_LEGACY_VERSION; Assert-LastExitCode `
    }

FROM fetch AS aws-iam-authenticator
ARG AWS_IAM_AUTHENTICATOR_VERSION=0.7.17
RUN . C:\build\export-changes.ps1; Export-Changes aws-iam-authenticator { `
        C:\build\choco-install.ps1 aws-iam-authenticator $Env:AWS_IAM_AUTHENTICATOR_VERSION; Assert-LastExitCode `
    }

FROM fetch AS kubelogin
ARG KUBELOGIN_VERSION=0.2.18
RUN . C:\build\export-changes.ps1; Export-Changes kubelogin { `
        C:\build\choco-install.ps1 azure-kubelogin $Env:KUBELOGIN_VERSION; Assert-LastExitCode `
    }

FROM fetch AS octopus-client
ARG OCTOPUS_CLIENT_VERSION=21.12.2734
RUN . C:\build\export-changes.ps1; Export-Changes octopus-client { `
        Install-Package Octopus.Client -Source https://www.nuget.org/api/v2 -SkipDependencies -Force -RequiredVersion $Env:OCTOPUS_CLIENT_VERSION | Out-Null `
    }

# https://docs.aws.amazon.com/powershell/latest/userguide/pstools-getting-set-up-windows.html#ps-installing-awspowershellnetcore
FROM fetch AS aws-powershell
ARG AWS_POWERSHELL_VERSION=5.0.218
RUN . C:\build\export-changes.ps1; Export-Changes aws-powershell { `
        Install-Module -Name AWSPowerShell.NetCore -RequiredVersion $Env:AWS_POWERSHELL_VERSION -Force; `
        Get-ChildItem (Get-Module -ListAvailable AWSPowerShell.NetCore).ModuleBase -Recurse -Filter *-help.xml | Remove-Item -Force `
    }

# Enable-AzureRmAlias writes the AllUsers profile of Windows PowerShell.
# https://learn.microsoft.com/en-us/powershell/azure/install-azps-windows
FROM fetch AS azure-powershell
ARG AZURE_POWERSHELL_VERSION=15.6.1
RUN . C:\build\export-changes.ps1; Export-Changes azure-powershell { `
        Install-Module -Name Az -AllowClobber -Scope AllUsers -MaximumVersion $Env:AZURE_POWERSHELL_VERSION -Force; `
        Enable-AzureRmAlias -Scope LocalMachine; `
        Get-ChildItem (Get-Module -ListAvailable Az, Az.*).ModuleBase -Recurse -Filter *-help.xml | Remove-Item -Force `
    }

# The bicep setting prevents an az warning: https://github.com/Azure/arm-deploy/issues/173
# AZURE_CORE_COLLECT_TELEMETRY stops the background telemetry upload during this RUN.
FROM fetch AS azure-cli
ARG AZURE_CLI_VERSION=2.92.0
RUN . C:\build\export-changes.ps1; Export-Changes azure-cli { `
        C:\build\choco-install.ps1 azure-cli $Env:AZURE_CLI_VERSION; Assert-LastExitCode; `
        $Env:AZURE_CORE_COLLECT_TELEMETRY = 'no'; `
        & 'C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin\az.cmd' config set bicep.use_binary_from_path=false; Assert-LastExitCode `
    }

# gcloudsdk only adds the SDK to the user PATH; also add it to the machine PATH for all users.
FROM python AS google-cloud-cli
COPY --from=seven-zip C:\out\ C:\
ARG GOOGLE_CLOUD_CLI_VERSION=592.0.0
RUN . C:\build\export-changes.ps1; Export-Changes google-cloud-cli { `
        C:\build\choco-install.ps1 gcloudsdk $Env:GOOGLE_CLOUD_CLI_VERSION; Assert-LastExitCode; `
        $sdk = 'C:\ProgramData\chocolatey\lib\gcloudsdk\tools\google-cloud-sdk'; `
        & ($sdk + '\bin\gcloud.cmd') components install gke-gcloud-auth-plugin --quiet; Assert-LastExitCode; `
        Get-ChildItem $sdk -Recurse -Directory -Filter __pycache__ | Remove-Item -Recurse -Force; `
        [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + $sdk + '\bin', 'Machine') `
    }

FROM fetch AS aws-cli
ARG AWS_CLI_VERSION=2.39.6
RUN . C:\build\export-changes.ps1; Export-Changes aws-cli { `
        C:\build\choco-install.ps1 awscli $Env:AWS_CLI_VERSION; Assert-LastExitCode; `
        Remove-Item -Recurse -Force 'C:\Program Files\Amazon\AWSCLIV2\awscli\examples' `
    }

FROM fetch AS octopus-cli
ARG OCTOPUS_CLI_VERSION=2.21.1
RUN . C:\build\export-changes.ps1; Export-Changes octopus-cli { `
        C:\build\choco-install.ps1 octopus-cli $Env:OCTOPUS_CLI_VERSION; Assert-LastExitCode `
    }

FROM fetch AS eksctl
ARG EKSCTL_VERSION=0.226.0
RUN . C:\build\export-changes.ps1; Export-Changes eksctl { `
        C:\build\choco-install.ps1 eksctl $Env:EKSCTL_VERSION; Assert-LastExitCode `
    }

FROM fetch AS terraform
ARG TERRAFORM_VERSION=1.15.8
RUN . C:\build\export-changes.ps1; Export-Changes terraform { `
        C:\build\choco-install.ps1 terraform $Env:TERRAFORM_VERSION; Assert-LastExitCode `
    }

FROM fetch AS nodejs
ARG NODEJS_VERSION=24.22.1
RUN . C:\build\export-changes.ps1; Export-Changes nodejs { `
        C:\build\choco-install.ps1 nodejs-lts $Env:NODEJS_VERSION; Assert-LastExitCode `
    }

FROM fetch AS argocd
ARG ARGOCD_VERSION=3.4.2
RUN . C:\build\export-changes.ps1; Export-Changes argocd { `
        C:\build\choco-install.ps1 argocd-cli $Env:ARGOCD_VERSION; Assert-LastExitCode `
    }

FROM fetch AS helm
ARG HELM_VERSION=3.21.3
RUN . C:\build\export-changes.ps1; Export-Changes helm { `
        Invoke-WebRequest ('https://get.helm.sh/helm-v{0}-windows-amd64.zip' -f $Env:HELM_VERSION) -OutFile C:\build\helm.zip; `
        Expand-Archive C:\build\helm.zip -DestinationPath C:\build\helm; `
        Move-Item C:\build\helm\windows-amd64\helm.exe C:\Windows\System32\helm.exe `
    }

# C:\kubectl holds one kubectl-<version>.exe per supported minor version, each in its own stage so a
# patch changes one layer. The kubectl stage also writes the default kubectl.exe and sets the PATH.
FROM fetch AS kubectl-1.32
ARG KUBECTL_1_32_VERSION=1.32.12
RUN . C:\build\export-changes.ps1; Export-Changes kubectl-1.32 { `
        New-Item -ItemType Directory -Force C:\kubectl | Out-Null; `
        Invoke-WebRequest ('https://dl.k8s.io/release/v{0}/bin/windows/amd64/kubectl.exe' -f $Env:KUBECTL_1_32_VERSION) -OutFile ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_1_32_VERSION) `
    }

FROM fetch AS kubectl-1.33
ARG KUBECTL_1_33_VERSION=1.33.8
RUN . C:\build\export-changes.ps1; Export-Changes kubectl-1.33 { `
        New-Item -ItemType Directory -Force C:\kubectl | Out-Null; `
        Invoke-WebRequest ('https://dl.k8s.io/release/v{0}/bin/windows/amd64/kubectl.exe' -f $Env:KUBECTL_1_33_VERSION) -OutFile ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_1_33_VERSION) `
    }

FROM fetch AS kubectl-1.34
ARG KUBECTL_1_34_VERSION=1.34.4
RUN . C:\build\export-changes.ps1; Export-Changes kubectl-1.34 { `
        New-Item -ItemType Directory -Force C:\kubectl | Out-Null; `
        Invoke-WebRequest ('https://dl.k8s.io/release/v{0}/bin/windows/amd64/kubectl.exe' -f $Env:KUBECTL_1_34_VERSION) -OutFile ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_1_34_VERSION) `
    }

FROM fetch AS kubectl-1.35
ARG KUBECTL_1_35_VERSION=1.35.1
RUN . C:\build\export-changes.ps1; Export-Changes kubectl-1.35 { `
        New-Item -ItemType Directory -Force C:\kubectl | Out-Null; `
        Invoke-WebRequest ('https://dl.k8s.io/release/v{0}/bin/windows/amd64/kubectl.exe' -f $Env:KUBECTL_1_35_VERSION) -OutFile ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_1_35_VERSION) `
    }

FROM fetch AS kubectl
ARG KUBECTL_VERSION=1.36.1
RUN . C:\build\export-changes.ps1; Export-Changes kubectl { `
        New-Item -ItemType Directory -Force C:\kubectl | Out-Null; `
        Invoke-WebRequest ('https://dl.k8s.io/release/v{0}/bin/windows/amd64/kubectl.exe' -f $Env:KUBECTL_VERSION) -OutFile ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_VERSION); `
        Copy-Item ('C:\kubectl\kubectl-{0}.exe' -f $Env:KUBECTL_VERSION) C:\Windows\System32\kubectl.exe; `
        [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';C:\kubectl', 'Machine') `
    }

# Final image.
# A changed layer invalidates every layer after it, so ad hoc CVE patch releases download from the
# first changed layer to the end. (Quarterly releases change everything, so order is irrelevant.)
# Order layers by fewer CVE patches per MB first:
#   1. No patches between quarterly releases.
#   2. Large, rarely patched.
#   3. Go tools (a Go stdlib CVE needs a new release of every Go tool).
#   4. Frequently patched, smallest last.
# Each LABEL records the tool version in the image history.
FROM chocolatey
COPY --from=octopus-cli-legacy C:\out\ C:\
LABEL com.octopus.workers.octopus-cli-legacy.version="9.1.7"
COPY --from=scriptcs C:\out\ C:\
LABEL com.octopus.workers.scriptcs.version="0.17.1"
COPY --from=dotnet-runtime C:\out\ C:\
LABEL com.octopus.workers.dotnet-runtime.version="8.0.27"

COPY --from=azure-powershell C:\out\ C:\
LABEL com.octopus.workers.azure-powershell.version="15.6.1"
COPY --from=aws-powershell C:\out\ C:\
LABEL com.octopus.workers.aws-powershell.version="5.0.218"
COPY --from=azure-cli C:\out\ C:\
LABEL com.octopus.workers.azure-cli.version="2.92.0"

COPY --from=eksctl C:\out\ C:\
LABEL com.octopus.workers.eksctl.version="0.226.0"
COPY --from=kubectl C:\out\ C:\
LABEL com.octopus.workers.kubectl.version="1.36.1"
COPY --from=kubectl-1.35 C:\out\ C:\
LABEL com.octopus.workers.kubectl-1.35.version="1.35.1"
COPY --from=kubectl-1.34 C:\out\ C:\
LABEL com.octopus.workers.kubectl-1.34.version="1.34.4"
COPY --from=kubectl-1.33 C:\out\ C:\
LABEL com.octopus.workers.kubectl-1.33.version="1.33.8"
COPY --from=kubectl-1.32 C:\out\ C:\
LABEL com.octopus.workers.kubectl-1.32.version="1.32.12"
COPY --from=google-cloud-cli C:\out\ C:\
LABEL com.octopus.workers.google-cloud-cli.version="592.0.0"
COPY --from=terraform C:\out\ C:\
LABEL com.octopus.workers.terraform.version="1.15.8"
COPY --from=kubelogin C:\out\ C:\
LABEL com.octopus.workers.kubelogin.version="0.2.18"
COPY --from=aws-iam-authenticator C:\out\ C:\
LABEL com.octopus.workers.aws-iam-authenticator.version="0.7.17"

COPY --from=git C:\out\ C:\
LABEL com.octopus.workers.git.version="2.54.0"
COPY --from=java-jdk C:\out\ C:\
LABEL com.octopus.workers.java-jdk.version="25.0.0.1"
COPY --from=argocd C:\out\ C:\
LABEL com.octopus.workers.argocd.version="3.4.2"
COPY --from=aws-cli C:\out\ C:\
LABEL com.octopus.workers.aws-cli.version="2.39.6"
COPY --from=helm C:\out\ C:\
LABEL com.octopus.workers.helm.version="3.21.3"
COPY --from=octopus-cli C:\out\ C:\
LABEL com.octopus.workers.octopus-cli.version="2.21.1"
COPY --from=nodejs C:\out\ C:\
LABEL com.octopus.workers.nodejs.version="24.22.1"
COPY --from=python C:\out\ C:\
LABEL com.octopus.workers.python.version="3.14.5"
LABEL com.octopus.workers.pip.version="26.1.2"
COPY --from=octopus-client C:\out\ C:\
LABEL com.octopus.workers.octopus-client.version="21.12.2734"
COPY --from=nuget-cli C:\out\ C:\
LABEL com.octopus.workers.nuget-cli.version="7.6.0"
COPY --from=seven-zip C:\out\ C:\
LABEL com.octopus.workers.seven-zip.version="26.0.0"

RUN C:\ProgramData\worker-tools\apply-env.ps1

# Generated; do not edit.
COPY versions.image.json C:\ProgramData\worker-tools\versions.json
