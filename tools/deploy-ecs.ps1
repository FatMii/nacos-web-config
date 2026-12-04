# 把 website/ 同步到 ECS 上的 nacos.fatmii.com
#
#   pwsh -File tools\deploy-ecs.ps1
#
# 前提：本机已有免密登录 ECS 的密钥（默认 ~/.ssh/id_ed25519_fatmii）。
# 只发布静态文件，不动 nginx 配置；配置改动要自己 nginx -t 后 reload。

param(
  [string]$Key = "$env:USERPROFILE\.ssh\id_ed25519_fatmii",
  [string]$Server = "root@47.106.222.91",
  [string]$RemoteDir = "/var/www/nacos",
  [string]$CheckUrl = "https://nacos.fatmii.com/"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root "website"
if (-not (Test-Path $src)) { throw "找不到 $src" }
if (-not (Test-Path $Key)) { throw "找不到密钥 $Key" }

$tgz = Join-Path $env:TEMP "nacos-site.tgz"
if (Test-Path $tgz) { Remove-Item $tgz -Force }

Push-Location $src
try { tar -czf $tgz --exclude=.DS_Store . } finally { Pop-Location }

$size = [math]::Round((Get-Item $tgz).Length / 1MB, 2)
Write-Host "打包完成：$size MB" -ForegroundColor Cyan

scp -i $Key -q $tgz "${Server}:/tmp/nacos-site.tgz"
Write-Host "上传完成" -ForegroundColor Cyan

ssh -i $Key $Server "rm -rf /tmp/nacos-stage && mkdir -p /tmp/nacos-stage && tar -xzf /tmp/nacos-site.tgz -C /tmp/nacos-stage && rm -rf $RemoteDir && mkdir -p $RemoteDir && cp -a /tmp/nacos-stage/. $RemoteDir/ && chown -R root:root $RemoteDir && find $RemoteDir -type d -exec chmod 755 {} + && find $RemoteDir -type f -exec chmod 644 {} + && rm -rf /tmp/nacos-stage && echo DEPLOYED"

$code = (curl.exe -s -o NUL -w "%{http_code}" --max-time 20 $CheckUrl)
Write-Host "线上检查 $CheckUrl -> $code" -ForegroundColor $(if ($code -eq "200") { "Green" } else { "Red" })
