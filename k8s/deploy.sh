#!/bin/bash

set -e

echo "============================================"
echo "  Guess Game - Deploy no K3D"
echo "============================================"
echo ""

# Verificar se kubectl está disponível
if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl não encontrado. Instale antes de continuar."
    exit 1
fi

# Verificar se k3d está disponível
if ! command -v k3d &> /dev/null; then
    echo "❌ k3d não encontrado. Instale antes de continuar."
    exit 1
fi

echo "✅ kubectl e k3d encontrados"
echo ""

# Verificar se o cluster existe
if k3d cluster list | grep -q "guess-cluster"; then
    echo "⚠️  Cluster 'guess-cluster' já existe."
    read -p "Deseja recriá-lo? (s/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Ss]$ ]]; then
        echo "🗑️  Deletando cluster existente..."
        k3d cluster delete guess-cluster
    else
        echo "✅ Usando cluster existente"
    fi
fi

# Criar cluster se não existir
if ! k3d cluster list | grep -q "guess-cluster"; then
    echo "🚀 Criando cluster K3D..."
    k3d cluster create guess-cluster \
        --port "30080:30080@server:0" \
        --port "30500:30500@server:0"
    echo "✅ Cluster criado"
else
    echo "✅ Cluster já está rodando"
fi

echo ""
echo "🔧 Corrigindo kubeconfig..."
KUBECONFIG_PATH="$HOME/.kube/config"
NEW_CONFIG=$(k3d kubeconfig get guess-cluster 2>/dev/null)
if [ -z "$NEW_CONFIG" ]; then
    echo "❌ Não foi possível obter o kubeconfig do cluster."
    exit 1
fi
echo "$NEW_CONFIG" | sed 's|https://host\.docker\.internal:\([0-9]*\)|https://127.0.0.1:\1|g' > "$KUBECONFIG_PATH"
echo "✅ Kubeconfig corrigido"

echo ""
echo "⏳ Aguardando API do cluster responder..."
READY=false
for i in $(seq 1 30); do
    if kubectl get nodes 2>/dev/null | grep -q "Ready"; then
        READY=true
        break
    fi
    sleep 5
done

if [ "$READY" = false ]; then
    echo "❌ Cluster não respondeu a tempo."
    exit 1
fi
echo "✅ Cluster pronto"

echo ""
echo "📦 Aplicando manifestos Kubernetes..."
echo ""

# Aplicar na ordem correta
kubectl apply --validate=false -f namespace.yaml
echo "  ✓ Namespace criado"

kubectl apply --validate=false -f postgres-secret.yaml
echo "  ✓ Secret do Postgres criado"

kubectl apply --validate=false -f backend-configmap.yaml
echo "  ✓ ConfigMap do Backend criado"

kubectl apply --validate=false -f postgres-pvc.yaml
echo "  ✓ PVC do Postgres criado"

kubectl apply --validate=false -f postgres-deployment.yaml
echo "  ✓ Postgres Deployment e Service criados"

kubectl apply --validate=false -f backend-deployment.yaml
echo "  ✓ Backend Deployment e Service criados"

kubectl apply --validate=false -f backend-hpa.yaml
echo "  ✓ HPA do Backend criado"

kubectl apply --validate=false -f frontend-deployment.yaml
echo "  ✓ Frontend Deployment e Service criados"

echo ""
echo "⏳ Aguardando pods ficarem prontos..."
echo ""

kubectl wait --for=condition=ready pod -l app=postgres -n guess-game --timeout=120s
echo "  ✓ Postgres pronto"

kubectl wait --for=condition=ready pod -l app=backend -n guess-game --timeout=120s
echo "  ✓ Backend pronto"

kubectl wait --for=condition=ready pod -l app=frontend -n guess-game --timeout=120s
echo "  ✓ Frontend pronto"

echo ""
echo "============================================"
echo "  ✅ Deploy concluído com sucesso!"
echo "============================================"
echo ""
echo "📊 Status dos pods:"
kubectl get pods -n guess-game
echo ""
echo "🌐 Serviços disponíveis:"
kubectl get svc -n guess-game
echo ""
echo "📈 HPA:"
kubectl get hpa -n guess-game
echo ""
echo "🎮 Acesse a aplicação:"
echo "   Frontend: http://localhost:30080"
echo "   Backend:  http://localhost:30500"
echo ""
echo "🔍 Para monitorar os pods:"
echo "   kubectl get pods -n guess-game -w"
echo ""
echo "🗑️  Para remover tudo:"
echo "   k3d cluster delete guess-cluster"
echo ""
