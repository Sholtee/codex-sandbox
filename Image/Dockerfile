#############################################################################
#                                                                           #
# Dockerfile                                                                #
#                                                                           #
# Author: Denes Solti                                                       #
#                                                                           #
#############################################################################

# Require the image versions from dependencies.yml before pulling any base image.

ARG DOTNET_VERSION
ARG NODE_VERSION
ARG UV_VERSION
ARG DEBIAN_VERSION
# Microsoft's image supplies the .NET SDK and PowerShell, both absent from Trixie's repositories.
FROM mcr.microsoft.com/dotnet/sdk:${DOTNET_VERSION:?} AS dotnet
# Trixie packages Node 20. The official image lets us track Node Current with its bundled npm and npx.
FROM node:${NODE_VERSION:?}-${DEBIAN_VERSION:?} AS node
# Use Astral's uv and uvx binaries because Debian Trixie and its backports lack a uv CLI package.
FROM ghcr.io/astral-sh/uv:${UV_VERSION:?} AS uv
FROM debian:${DEBIAN_VERSION:?}

# BuildKit supplies amd64/arm64.
ARG TARGETARCH

ENV POWERSHELL_TELEMETRY_OPTOUT=true \
    POWERSHELL_UPDATECHECK=Off \
    DOTNET_ROOT=/usr/share/dotnet \
    DOTNET_CLI_TELEMETRY_OPTOUT=true

COPY --from=dotnet /usr/share/dotnet /usr/share/dotnet
COPY --from=dotnet /usr/share/powershell /usr/share/powershell
COPY --from=node /usr/local/ /usr/local/
COPY --from=uv /uv /uvx /usr/local/bin/

ARG APT_PACKAGES
ARG CHATGPT_VERSION
ARG UV_PACKAGES
COPY Install-Desktop.ps1 /tmp/Install-Desktop.ps1
COPY container-browser.desktop /usr/share/applications/container-browser.desktop

# Keep the APT index until the desktop installer has resolved the local .deb's dependencies.
RUN apt-get update \
    && printf '%s\n' "$APT_PACKAGES" \
        | sed 's/#.*//' \
        | xargs -r apt-get install -y --no-install-recommends \
    && ln -s /usr/share/dotnet/dotnet /usr/local/bin/dotnet \
    && ln -s /usr/share/powershell/pwsh /usr/bin/pwsh \
    && /usr/sbin/add-shell /usr/bin/pwsh \
    && pwsh -NoLogo -NoProfile -NonInteractive -File /tmp/Install-Desktop.ps1 \
    && rm -rf /tmp/Install-Desktop.ps1 /var/lib/apt/lists/*

COPY Start-Desktop.ps1 Test-Desktop.ps1 Test-Development.ps1 /usr/local/bin/
COPY --chmod=0755 launch-chatgpt.sh container-browser.sh /usr/local/bin/
COPY config.toml AGENTS.md /etc/codex/

# Throwaway local viewer password, visible in the source and image metadata.
# Use 6-8 printable ASCII characters; override VNC_PASSWORD at runtime to change it.
ENV VNC_PASSWORD=codexdev \
    CODEX_HOME=/home/codex/.codex \
    NUGET_HTTP_CACHE_PATH=/workspace/Artifacts/NuGet/http-cache \
    DISPLAY=:1 \
    XDG_RUNTIME_DIR=/tmp/runtime-codex \
    SHELL=/usr/bin/pwsh \
    BROWSER=/usr/local/bin/container-browser.sh

USER codex
WORKDIR /workspace

ENTRYPOINT ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-File", "/usr/local/bin/Start-Desktop.ps1"]
