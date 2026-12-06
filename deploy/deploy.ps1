# =============================================================
# AWS の EC2 にアプリをデプロイする（段階3）
# リポジトリのフォルダで、PowerShell から打つ：  .\deploy\deploy.ps1
# ビルドを省く（もうビルドしてある）ときは：      .\deploy\deploy.ps1 -SkipBuild
#
# 1. 画面（npm）とバックエンド（Maven）をビルドする
# 2. EC2 の住所・RDS の住所・パスワードを、Terraform の記録から読む（パスワードは画面に出さない）
# 3. .jar と画面のファイル、設定ファイルを、SSH（scp）で EC2 に送る
# 4. EC2 で、設定ファイルを置き、Spring Boot（サービス）と Nginx を動かし直す
# 5. EC2 の中から、Spring Boot と Nginx が答えるか確かめる
# =============================================================

param([switch]$SkipBuild)

$ErrorActionPreference = 'Stop'
# EC2 に文字を渡すとき、先頭に目に見えない印（BOM）を付けない（付くと、Linux が命令や設定を読めない）。
# PowerShell 5.1 では、これだけでは付くことがあるので、EC2 側でも sed で取り除く（$fromPs）
$OutputEncoding = New-Object System.Text.UTF8Encoding $false
# EC2 から返ってくる日本語が「?」に化けないようにする
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$fromPs = "sed '1s/^\xEF\xBB\xBF//' | tr -d '\r'"
$repo = Split-Path -Parent $PSScriptRoot
$ssh = Join-Path $env:WINDIR 'System32\OpenSSH\ssh.exe'
$scp = Join-Path $env:WINDIR 'System32\OpenSSH\scp.exe'
$key = Join-Path $env:USERPROFILE '.ssh\taskapp-aws'
$opts = @('-i', $key, '-o', 'BatchMode=yes', '-o', 'StrictHostKeyChecking=accept-new')

function Assert-Success([string]$step) {
    if ($LASTEXITCODE -ne 0) { throw "$step に失敗しました（終了コード $LASTEXITCODE）" }
}

# ---- 1. ビルド ----
if (-not $SkipBuild) {
    Write-Host '=== 1. 画面をビルド（npm run build）'
    Push-Location (Join-Path $repo 'frontend')
    try { npm.cmd run build; Assert-Success '画面のビルド' } finally { Pop-Location }

    Write-Host '=== 1. バックエンドをビルド（mvnw package）'
    Push-Location (Join-Path $repo 'backend')
    try { .\mvnw.cmd -q -DskipTests package; Assert-Success 'バックエンドのビルド' } finally { Pop-Location }
}
$jar = Get-ChildItem (Join-Path $repo 'backend\target\taskboard-*.jar') | Where-Object { $_.Name -notlike '*.original' } | Select-Object -First 1
$web = Join-Path $repo 'backend\src\main\resources\static'
if (-not $jar) { throw '.jar が見つかりません。-SkipBuild を付けずに、もう一度打ってください' }
if (-not (Test-Path (Join-Path $web 'index.html'))) { throw '画面のファイルが見つかりません。-SkipBuild を付けずに、もう一度打ってください' }

# ---- 2. Terraform の記録から読む ----
Write-Host '=== 2. EC2 と RDS の住所を読む'
Push-Location (Join-Path $repo 'terraform')
try {
    $ip = terraform output -raw ec2_public_ip; Assert-Success 'EC2 の住所を読む'
    $db = terraform output -raw db_endpoint; Assert-Success 'RDS の住所を読む'
    $pw = terraform output -raw db_password; Assert-Success 'RDS のパスワードを読む'
} finally { Pop-Location }
$target = "ec2-user@$ip"
Write-Host "    EC2: $ip"

# ---- 3. 送る ----
$stamp = Get-Date -Format 'yyyyMMddHHmmss'
Write-Host '=== 3. EC2 に送る'
& $scp @opts -q $jar.FullName "${target}:/tmp/taskapp.jar"; Assert-Success '.jar を送る'
& $scp @opts -q -r $web "${target}:/tmp/taskapp-web-$stamp"; Assert-Success '画面のファイルを送る'
& $scp @opts -q (Join-Path $repo 'deploy\taskapp.service') (Join-Path $repo 'deploy\nginx\taskapp.conf') "${target}:/tmp/"; Assert-Success '設定ファイルを送る'

# RDS につなぐための設定は、パスワードを含むので、コマンドの文字には書かず、SSH の入力で渡す
$envText = "SPRING_DATASOURCE_URL=jdbc:postgresql://${db}:5432/taskboard`nSPRING_DATASOURCE_USERNAME=taskboard`nTASKBOARD_DB_PASSWORD=$pw`n"
$envText | & $ssh @opts $target "$fromPs | sudo install -m 600 -o root -g root /dev/stdin /etc/taskapp.env"; Assert-Success 'RDS の設定を置く'

# ---- 4. EC2 で置いて、動かし直す ----
Write-Host '=== 4. EC2 で設定を置き、動かし直す'
$remote = @'
set -e
sudo install -d -m 755 /opt/taskapp /opt/taskapp/releases
sudo install -m 644 /tmp/taskapp.jar /opt/taskapp/app.jar
sudo cp -r /tmp/taskapp-web-STAMP /opt/taskapp/releases/web-STAMP
sudo chmod -R a+rX /opt/taskapp/releases/web-STAMP
sudo ln -sfn /opt/taskapp/releases/web-STAMP /opt/taskapp/web
sudo install -m 644 /tmp/taskapp.service /etc/systemd/system/taskapp.service
sudo install -m 644 /tmp/taskapp.conf /etc/nginx/default.d/taskapp.conf
sudo systemctl daemon-reload
sudo systemctl enable --quiet taskapp
sudo systemctl restart taskapp
sudo nginx -t -q
sudo systemctl reload nginx
echo "=== 5. 確かめる（Spring Boot の起動を待つ。最大 2 分）"
for i in $(seq 1 60); do curl -sf -o /dev/null http://127.0.0.1:8080/api/board && break; sleep 2; done
curl -s -o /dev/null -w "    Spring Boot（8080）: %{http_code}\n" http://127.0.0.1:8080/api/board
curl -s -o /dev/null -w "    Nginx 経由の API（80）: %{http_code}\n" http://127.0.0.1/api/board
curl -s -o /dev/null -w "    Nginx の画面（80）: %{http_code}\n" http://127.0.0.1/
'@ -replace 'STAMP', $stamp
$remote | & $ssh @opts $target "$fromPs | bash -s"; Assert-Success 'EC2 での設定'

Write-Host ''
Write-Host "できました。ブラウザで http://$ip を開いてください。"
