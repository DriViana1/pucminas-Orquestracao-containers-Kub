# Script de deploy para Windows (PowerShell)

$ErrorActionPreference = "Continue"

Write-Host "============================================"
Write-Host "  Guess Game - Deploy no K3D"
Write-Host "============================================"
Write-Host ""

# Verificar kubectl
if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
    Write-Host "kubectl não encontrado. Instale antes de continuar." 
    exit 1
}

# Verificar k3d
if (-not (Get-Command k3d -ErrorAction SilentlyContinue)) {
    Write-Host "k3d não encontrado. Instale antes de continuar." 
    exit 1
}

Write-Host "kubectl e k3d encontrados" 
Write-Host ""

# Verificar se o cluster existe
$clusterExists = k3d cluster list | Select-String "guess-cluster"

if ($clusterExists) {
    Write-Host "Cluster 'guess-cluster' já existe." 
    $recreate = Read-Host "Deseja recriá-lo? (s/N)"
    if ($recreate -match "^[Ss]$") {
        Write-Host "Deletando cluster existente..." 
        k3d cluster delete guess-cluster
        $clusterExists = $false
    } else {
        Write-Host "Usando cluster existente" 
    }
}

# Criar cluster se não existir
if (-not $clusterExists) {
    Write-Host "Criando cluster K3D..."
    k3d cluster create guess-cluster --port "30080:30080@server:0" --port "30500:30500@server:0"
    Write-Host "Cluster criado" 
}

# Corrigir kubeconfig: host.docker.internal nao resolve no Windows
# Substitui pelo IP 127.0.0.1 com a porta atual do cluster
Write-Host ""
Write-Host "Corrigindo kubeconfig"
$kubeconfigPath = "$env:USERPROFILE\.kube\config"
$apiPort = $null
$retries = 0
while (-not $apiPort -and $retries -lt 10) {
    $apiPort = (docker ps --filter "name=k3d-guess-cluster-serverlb" --format "{{.Ports}}" |
        Select-String -Pattern '0\.0\.0\.0:(\d+)->6443' |
        ForEach-Object { $_.Matches[0].Groups[1].Value })
    if (-not $apiPort) {
        Start-Sleep -Seconds 2
        $retries++
    }
}

if ($apiPort) {
    $content = Get-Content $kubeconfigPath -Raw
    $content = $content -replace 'https://host\.docker\.internal:\d+', "https://127.0.0.1:$apiPort"
    [System.IO.File]::WriteAllText($kubeconfigPath, $content)
    Write-Host "Kubeconfig corrigido (porta $apiPort)" 
} else {
    Write-Host "Não foi possível detectar a porta do cluster." 
    exit 1
}

# Aguarda a API do cluster responder
Write-Host ""
Write-Host "Aguardando API do cluster" 
$ready = $false
$retries = 0
while (-not $ready -and $retries -lt 30) {
    $result = kubectl get nodes 2>&1
    if ($result -match "Ready") {
        $ready = $true
    } else {
        Start-Sleep -Seconds 5
        $retries++
    }
}

if (-not $ready) {
    Write-Host "Cluster não respondeu a tempo." 
    exit 1
}
Write-Host "Cluster pronto" 

Write-Host ""
Write-Host "Aplicando manifestos Kubernetes..."
Write-Host ""

# Aplicar na ordem correta
kubectl apply --validate=false -f namespace.yaml
Write-Host "Namespace Ok "

kubectl apply --validate=false -f postgres-secret.yaml
Write-Host "Secret Postgres Ok "

kubectl apply --validate=false -f backend-configmap.yaml
Write-Host "ConfigMap do Backend Ok" 

kubectl apply --validate=false -f postgres-pvc.yaml
Write-Host "PVC Postgres Ok" 

kubectl apply --validate=false -f postgres-deployment.yaml
Write-Host "Postgres Deployment e Service Ok" 

kubectl apply --validate=false -f backend-deployment.yaml
Write-Host "Backend Deployment e Service Ok" 

kubectl apply --validate=false -f backend-hpa.yaml
Write-Host "HPA do Backend Ok" 

kubectl apply --validate=false -f frontend-deployment.yaml
Write-Host "Frontend Deployment e Service Ok" 

Write-Host ""
Write-Host "Aguardando pods..." 
Write-Host ""

kubectl wait --for=condition=ready pod -l app=postgres -n guess-game --timeout=120s
Write-Host "Postgres Ok" 

kubectl wait --for=condition=ready pod -l app=backend -n guess-game --timeout=120s
Write-Host "Backend Ok" 

kubectl wait --for=condition=ready pod -l app=frontend -n guess-game --timeout=120s
Write-Host "Frontend Ok" 

Write-Host ""
Write-Host "============================================"
Write-Host "Deploy concluído com sucesso!" 
Write-Host "============================================"
Write-Host ""
Write-Host "Status dos pods:"
kubectl get pods -n guess-game
Write-Host ""
Write-Host "Serviços disponíveis:"
kubectl get svc -n guess-game
Write-Host ""
Write-Host "HPA:"
kubectl get hpa -n guess-game
Write-Host ""
Write-Host "Acesse a aplicação: http://localhost:30080"
Write-Host ""
Write-Host "Monitorar os pods: kubectl get pods -n guess-game -w" 
Write-Host ""
Write-Host "Para remover: k3d cluster delete guess-cluster"
Write-Host ""
