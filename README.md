# Worker Tools

Officially sanctioned worker images for Octopus Deploy available on [docker hub](https://hub.docker.com/r/octopusdeploy/worker-tools)

| Operating System         | Installed Tools and Versions                                                                                                                         | Release |
|--------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------|---------|
| Ubuntu 22.04              | [Installed tools](./ubuntu.22.04/README.md) ([Dockerfile](https://github.com/OctopusDeploy/WorkerTools/blob/main/ubuntu.22.04/Dockerfile))          |[![ubuntu-worker-tools Latest Production Release](https://deploy.octopus.app/api/Spaces-1163/projects/worker-tools-vnext/badge/production/latest_release)](https://deploy.octopus.app/app#/Spaces-1163/projects/worker-tools-vnext)|
| Ubuntu 24.04              | [Installed tools](./ubuntu.24.04/README.md) ([Dockerfile](https://github.com/OctopusDeploy/WorkerTools/blob/main/ubuntu.24.04/Dockerfile))          |[![ubuntu-worker-tools-multi-arch Latest Production Release](https://deploy.octopus.app/api/Spaces-1163/projects/worker-tools-vnext/badge/production/latest_release)](https://deploy.octopus.app/app#/Spaces-1163/projects/worker-tools-vnext)|
| Windows Server Core 2022 | [Installed tools](./windows.ltsc2022/README.md) ([Dockerfile](https://github.com/OctopusDeploy/WorkerTools/blob/main/windows.ltsc2022/Dockerfile))   |[![windows-worker-tools Latest Production Release](https://deploy.octopus.app/api/Spaces-1163/projects/worker-tools-vnext/badge/production/latest_release)](https://deploy.octopus.app/app#/Spaces-1163/projects/worker-tools-vnext)|
| Windows Server Core 2025 | [Installed tools](./windows.ltsc2025/README.md) ([Dockerfile](https://github.com/OctopusDeploy/WorkerTools/blob/main/windows.ltsc2025/Dockerfile))   |[![windows-2025-worker-tools Latest Production Release](https://deploy.octopus.app/api/Spaces-1163/projects/worker-tools-vnext/badge/production/latest_release)](https://deploy.octopus.app/app#/Spaces-1163/projects/worker-tools-vnext)|

## Management

The Worker Tools images provided by this repository are currently updated on a best-effort basis. This repository should contain the latest stable versions of all of the tools.

If you want a tool version that is not yet available, PRs are welcome. 

If the tools or the way they are managed don't fit your particular use case, it is easy to [create your own images](https://octopus.com/docs/projects/steps/execution-containers-for-workers#which-image) to use as execution containers.

Our Dockerfiles are structured for better caching and layer sharing, so they may not be a good template for your own image. If you build your own execution container, the only real prerequisite is what self-contained .NET apps such as Calamari need. On Linux, a good starting point is the [`dotnet/runtime-deps`](https://hub.docker.com/r/microsoft/dotnet-runtime-deps) image. On Windows, use a Windows Server `ltsc2025` or newer base image. See [Custom Docker images](https://octopus.com/docs/projects/steps/execution-containers-for-workers#custom-docker-images) for the full requirements.

## Getting Started

See the docs to get started using the `octopusdeploy/worker-tools` image as an [execution container for workers](https://octopus.com/docs/deployment-process/execution-containers-for-workers).

The images we publish are [semantically versioned](https://semver.org/). To ensure stability within your deployment processes, we recommend using the full `major.minor.patch` tag when using the `octopusdeploy/worker-tools` image - for example, use `6.5.2-ubuntu.24.04`, not `ubuntu.24.04`.

## Contributing

### Updating tool versions

For `ubuntu.24.04` and `windows.ltsc2025`, `versions.json` is the single source of truth for every tool version. Edit it, then regenerate the Dockerfile `ARG` defaults and labels, the README list and the in-image manifest:

```bash
python3 scripts/generate_version_artifacts.py --image-dir ubuntu.24.04
python3 scripts/generate_version_artifacts.py --image-dir windows.ltsc2025
```

The Pester tests are generated from the same file (each tool's `test` command must report its pinned version), and `--check` fails if anything is out of date. Never edit a version in the Dockerfile directly: every `*_VERSION` ARG must belong to a tool in `versions.json`.

### Testing

To run these tests, you can see the instructions for [Ubuntu](#Ubuntu) and [Windows](#Windows)

N.B. start each block below from the project root directory.

### Ubuntu

Our tests are implemented in `Pester`, which relies on `PowerShell`.

```bash
cd ubuntu.24.04
docker build . -t worker-tools
docker build . -t worker-tools-tests -f Tests.Dockerfile --build-arg ContainerUnderTest=worker-tools
docker run -it -v `pwd`:/app worker-tools-tests pwsh
```

Then within the running docker container

```powershell
/app/scripts/run-tests.ps1
```

### Windows

```powershell
cd windows.ltsc2025
docker build . -t worker-tools
docker build . -t worker-tools-tests -f Tests.Dockerfile --build-arg ContainerUnderTest=worker-tools
docker run -it -v ${pwd}:c:\app worker-tools-tests pwsh
```

Then within the running docker container

```powershell
/app/scripts/run-tests.ps1
```
