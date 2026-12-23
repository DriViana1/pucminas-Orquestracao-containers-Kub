# Deploy com Helm para Windows (PowerShell)

$ErrorActionPreference = "Stop"

Write-Host "============================================"
Write-Host "  Guess Game - Deploy via Helm no K3D"
Write-Host "============================================"
Write-Host ""

# Caminho do Helm Chart
$chartPath = Join-Path $PSScriptRoot "helm\guess-game"

# 1. Verificar dependências

Write-Host "Verificando ferramentas..."

$helmCmd = Get-Command helm -ErrorAction SilentlyContinue

if ($helmCmd) {
    $helmExe = "helm"
}
else {
    $helmExe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" `
        -Recurse -Filter "helm.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}

if (-not $helmExe) {
    throw "Helm não encontrado. Instale com: winget install Helm.Helm"
}

if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
    throw "kubectl não encontrado. Instale antes de continuar."
}

if (-not (Get-Command k3d -ErrorAction SilentlyContinue)) {
    throw "k3d não encontrado. Instale antes de continuar."
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw "Docker não encontrado. Verifique a instalação e o funcionamento do Docker."
}

Write-Host "Helm, kubectl, k3d e Docker encontrados."
Write-Host ""

# 2. Validar o Helm Chart

if (-not (Test-Path $chartPath)) {
    throw "Helm Chart não encontrado: $chartPath"
}

Write-Host "Validando Helm Chart..."

& $helmExe lint $chartPath

if ($LASTEXITCODE -ne 0) {
    throw "Erro na validação do Helm Chart."
}

Write-Host "Helm Chart validado."
Write-Host ""

# 3. Verificar se o cluster existe

$clusterExists = k3d cluster list | Select-String "guess-cluster"

if ($clusterExists) {

    Write-Host "Cluster 'guess-cluster' já existe."

    $recreate = Read-Host "Deseja recriar o cluster? (s/N)"

    if ($recreate -match "^[Ss]$") {

        Write-Host "Removendo cluster existente..."

        k3d cluster delete guess-cluster

        if ($LASTEXITCODE -ne 0) {
            throw "Não foi possível remover o cluster."
        }

        $clusterExists = $false
    }
    else {
        Write-Host "Utilizando cluster existente."
    }
}

# 4. Criar cluster se necessário
if (-not $clusterExists) {

Write-Host "Criando cluster K3D..."

k3d cluster create guess-cluster `
    --port "30080:30080@server:0" `
    --port "30500:30500@server:0"

if ($LASTEXITCODE -ne 0) {
    throw "Falha ao criar o cluster K3D."
}

Write-Host "Cluster criado."
}

#5. Configurar kubeconfig 

Write-Host ""
Write-Host "Configurando acesso ao cluster..."

$kubeconfigPath = "$env:USERPROFILE\.kube\guess-game-config"

$kubeconfigDir = Split-Path $kubeconfigPath

if (-not (Test-Path $kubeconfigDir)) {
New-Item -ItemType Directory -Path $kubeconfigDir -Force | Out-Null
}

$kubeconfigContent = k3d kubeconfig get guess-cluster

if ($LASTEXITCODE -ne 0) {
throw "Não foi possível obter o kubeconfig do cluster."
}

$kubeconfigContent | Set-Content -Path $kubeconfigPath

# Corrigir host.docker.internal para 127.0.0.1 (não resolve corretamente no Windows)
$apiPort = (docker ps --filter "name=k3d-guess-cluster-serverlb" --format "{{.Ports}}" |
    Select-String -Pattern '0\.0\.0\.0:(\d+)->6443' |
    ForEach-Object { $_.Matches[0].Groups[1].Value })

if ($apiPort) {
    $content = Get-Content $kubeconfigPath -Raw
    $content = $content -replace 'https://host\.docker\.internal:\d+', "https://127.0.0.1:$apiPort"
    [System.IO.File]::WriteAllText($kubeconfigPath, $content)
}

$env:KUBECONFIG = $kubeconfigPath

Write-Host "Kubeconfig configurado: $kubeconfigPath"

#6. Aguardar o cluster ficar pronto

Write-Host ""
Write-Host "Aguardando os nós do cluster..."

kubectl wait --for=condition=Ready nodes --all --timeout=120s

if ($LASTEXITCODE -ne 0) {
throw "Cluster não ficou pronto dentro do tempo esperado."
}

Write-Host "Cluster pronto."

#7. Instalar ou atualizar a aplicação com Helm

Write-Host ""
Write-Host "Iniciando deploy via Helm..."

& $helmExe upgrade --install guess-game $chartPath --namespace guess-game --create-namespace --wait --timeout 180s

if ($LASTEXITCODE -ne 0) {
throw "Falha na instalação ou atualização do Helm Release."
}

Write-Host "Deploy via Helm concluído."

#8. Aguardar os componentes ficarem prontos

function Wait-ForPods {
param (
[string]$Component
)

Write-Host ""
Write-Host "Aguardando $Component ficar pronto..."

kubectl wait --for=condition=ready pod `
    -l "app=$Component" `
    -n guess-game `
    --timeout=120s

if ($LASTEXITCODE -ne 0) {
    throw "$Component não ficou pronto dentro do tempo esperado."
}

Write-Host "$Component pronto."

}

Wait-ForPods -Component "postgres"
Wait-ForPods -Component "backend"
Wait-ForPods -Component "frontend"

#9. Exibir informações da implantação

Write-Host ""
Write-Host "============================================"
Write-Host "  Deploy via Helm concluído!"
Write-Host "============================================"
Write-Host ""

Write-Host "Status dos Pods:"
kubectl get pods -n guess-game

Write-Host ""
Write-Host "Serviços disponíveis:"
kubectl get svc -n guess-game

Write-Host ""
Write-Host "Horizontal Pod Autoscaler:"
kubectl get hpa -n guess-game

Write-Host ""
Write-Host "Release Helm:"
& $helmExe status guess-game -n guess-game

Write-Host ""
Write-Host "Para monitorar os Pods:"
Write-Host "kubectl get pods -n guess-game -w"

Write-Host ""
Write-Host "Para remover a aplicação:"
Write-Host "helm uninstall guess-game -n guess-game"

Write-Host ""
Write-Host "Para remover o cluster:"
Write-Host "k3d cluster delete guess-cluster"

Write-Host ""