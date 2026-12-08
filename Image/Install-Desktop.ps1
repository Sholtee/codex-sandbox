#
# Install-Desktop.ps1
#
# Author: Denes Solti
#

#Requires -Version 7.6

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

# Runs only while building the image. Every package and setting stays inside it.

# Keep executables outside the persistent home so image upgrades also update
# existing profiles. Seed Serena's language-server cache at startup from the image.
uv venv --python /usr/bin/python3 /opt/serena
uv pip install --python /opt/serena/bin/python @(ConvertFrom-Json -InputObject $env:UV_PACKAGES)
ln --symbolic /opt/serena/bin/serena /usr/local/bin/serena
serena download-ls-dependencies csharp powershell typescript
Move-Item -LiteralPath /root/.serena/language_servers/static -Destination /opt/serena-language-servers
uv cache clean

curl --fail --location --retry 3 $(if ($env:CHATGPT_VERSION -eq 'latest') {
  "https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_$($env:TARGETARCH).deb"
} else {
  "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_${env:CHATGPT_VERSION}_$($env:TARGETARCH).deb"
}) --output /tmp/chatgpt.deb
apt-get install -y --no-install-recommends /tmp/chatgpt.deb
Remove-Item -LiteralPath /tmp/chatgpt.deb

git config --system --add safe.directory /workspace
useradd --create-home --uid 1000 --user-group --shell /usr/bin/pwsh codex
install -d -o codex -g codex -m 0700 /home/codex/.codex
install -d -o codex -g codex /workspace

# Preserve the package's URI handlers, applying the same container flags when
# a browser callback starts another app instance.
foreach ($path in (dpkg-query -L chatgpt)) {
  if ($path -like '/usr/share/applications/*.desktop') {
    Set-Content -LiteralPath $path -NoNewline -Value (
      (Get-Content -LiteralPath $path -Raw) -replace '(?m)^Exec=.*$', 'Exec=/usr/local/bin/launch-chatgpt.sh %U'
    )
  }
}
update-desktop-database /usr/share/applications
# Separate strings use Linux line endings even when this script was checked out
# with CRLF. A trailing CR makes xdg-mime ignore the configured desktop filename.
Set-Content -LiteralPath /etc/xdg/mimeapps.list -Value @(
  '[Default Applications]'
  'x-scheme-handler/http=container-browser.desktop'
  'x-scheme-handler/https=container-browser.desktop'
  'text/html=container-browser.desktop'
)
