# Jogo de Adivinhação — Kubernetes (K3D)
**Instituição:** PUC Minas - 2026
**Aluna:** Adriana Maria Santos Viana (código de aluno: 1513674)

---

Jogo de adivinhação com Flask (backend) e React (frontend), deployado em Kubernetes.

---

## 📋 Sobre o Jogo

O jogador cria uma senha secreta e outro jogador tenta adivinhar. O sistema fornece feedback sobre letras corretas e suas posições.

---

## Descrição das escolhas de infraestrutura e implantação

Para reimplementar a aplicação Guess Game utilizando os conceitos de Kubernetes, foi utilizado o **K3D** como ambiente de execução. O K3D permite executar cluster localmente utilizando container Docker.  
Optou-se por organizar a implantação utilizando **Helm Charts**, com os arquivos de configuração e implantação concentrados no diretório `/k8s` do repositório. Essa organização facilita a manutenção do projeto e permite instalar ou atualizar os componentes da aplicação de forma padronizada.

Organização da aplicação

A aplicação foi dividida em três componentes principais:
- **Frontend:** responsável pela interface com o usuário.
- **Backend:** responsável pelo processamento das regras e pela comunicação com o banco de dados.
- **PostgreSQL:** responsável pelo armazenamento das informações da aplicação.

Cada componente possui seu próprio Deployment e Service, permitindo que sejam gerenciados e atualizados de forma independente.

## Acesso à aplicação

Para disponibilizar a aplicação, foi utilizado o recurso **NodePort** no Service do Frontend.

Dessa forma, o acesso pode ser realizado diretamente pelo navegador, utilizando a porta 30080, sem a necessidade de instalar ou configurar um Ingress Controller.

Essa escolha atende ao requisito da atividade de permitir o acesso direto pela porta do Frontend e mantém a configuração mais simples para o ambiente local.

O Backend utiliza um Service do tipo NodePort na porta 30500, o que permite tanto o acesso externo à API quanto a comunicação interna entre os componentes do cluster. O PostgreSQL utiliza um Service interno do tipo ClusterIP, acessível apenas dentro do cluster.

## Banco de dados e armazenamento

Para o PostgreSQL, foi utilizado um Deployment com uma réplica e um Service para disponibilizar a conexão na porta 5432.

Também foi configurado um **PersistentVolumeClaim (PVC)** para permitir o armazenamento persistente dos dados. Com isso, os dados não ficam vinculados apenas ao ciclo de vida do Pod, evitando que sejam perdidos sempre que o container precisar ser recriado.

As credenciais de acesso ao banco foram configuradas por meio de um Secret do Kubernetes, evitando deixar essas informações diretamente nos manifestos do Deployment.

## Disponibilidade e monitoramento dos componentes

Foram configurados probes para acompanhar a condição dos containers e permitir que o Kubernetes identifique quando um componente está pronto para receber requisições ou apresenta algum problema.

No Frontend, foram utilizadas verificações HTTP (`readinessProbe` e `livenessProbe`) no caminho `/` para validar a disponibilidade da aplicação.

No Backend, as verificações HTTP apontam para o endpoint `/health` na porta 5000. A `readinessProbe` inicia após 10 segundos e a `livenessProbe` após 15 segundos, permitindo que o container tenha tempo de inicializar antes de receber tráfego.

No PostgreSQL, foram configuradas três probes utilizando o comando `pg_isready`:
- **startupProbe:** aguarda o banco inicializar completamente antes de as demais verificações começarem (até 150 segundos).
- **readinessProbe:** verifica se o banco está pronto para aceitar conexões.
- **livenessProbe:** verifica continuamente se o banco está saudável e reinicia o container em caso de falha consecutiva.

Também foram definidos `requests` e `limits` de CPU e memória nos containers, para definir os recursos mínimos esperados e limitar o consumo de recursos no cluster.

## Escalabilidade do Backend

Para atender ao requisito de escalabilidade, foi implementado um **Horizontal Pod Autoscaler (HPA)** para o Backend.
A configuração permite que o Kubernetes ajuste automaticamente a quantidade de Pods do Backend de acordo com o consumo de CPU.

Foram definidas o mínimo de 2 réplicas e o máximo de 5, utilizando 70% de utilização média de CPU como referência para o escalonamento.
Dessa forma, quando a demanda aumentar, o Kubernetes poderá aumentar a quantidade de instâncias do Backend. Quando o consumo diminuir, poderá reduzir a quantidade de réplicas, respeitando os limites definidos.

## Imagens Docker

As imagens utilizadas pela aplicação foram disponibilizadas no Docker Hub, conforme solicitado na atividade:

| Imagem | Tag | Link |
|---|---|---|
| `adrianamsviana1/guess-backend` | `latest` | [hub.docker.com/r/adrianamsviana1/guess-backend](https://hub.docker.com/r/adrianamsviana1/guess-backend) |
| `adrianamsviana1/guess-frontend` | `latest` | [hub.docker.com/r/adrianamsviana1/guess-frontend](https://hub.docker.com/r/adrianamsviana1/guess-frontend) |
| `postgres` | `15-alpine` | [hub.docker.com/_/postgres](https://hub.docker.com/_/postgres) |

Dessa maneira, a implantação pode ser realizada diretamente a partir das imagens publicadas, sem a necessidade de reconstruí-las durante a execução do projeto.

## Implantação com Helm

Foi utilizado Helm Charts para organizar os recursos Kubernetes e facilitar a implantação da aplicação.

O script `deploy-helm.ps1` automatiza as principais etapas, incluindo a verificação das ferramentas necessárias, a criação do cluster K3D quando necessário, a configuração de acesso ao cluster e a instalação ou atualização da aplicação por meio do Helm.

Também foram incluídas verificações para aguardar a disponibilidade dos componentes após a implantação.

Essa abordagem torna o processo mais simples e reproduzível, reduzindo a necessidade de executar manualmente vários comandos para colocar a aplicação em funcionamento.


---

## 🛠️ Pré-requisitos

Antes de executar, certifique-se de ter instalado:

- [K3D](https://k3d.io/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Docker](https://www.docker.com/)
- [Helm](https://helm.sh/docs/intro/install/) *(opcional — apenas para deploy via Helm Chart)*

---

## 🚀 Como Executar

### 1. Clone o repositório

```bash
git clone <URL_DO_REPOSITORIO>
cd guess_game
```

### 2. Execute o deploy

Há duas opções. Ambos os scripts criam o cluster automaticamente se ele não existir.

#### Opção A — Manifestos YAML (kubectl)

```powershell
cd k8s
.\deploy.ps1
```

#### Opção B — Helm Chart

```powershell
cd k8s
.\deploy-helm.ps1
```

O script localiza o `helm` automaticamente, inclusive se instalado via `winget`.

### 3. Aguarde a conclusão

O script aguarda todos os pods ficarem prontos e exibe o status final. Ao terminar, acesse:

- **Frontend:** http://localhost:30080
- **Backend:** http://localhost:30500

Para confirmar que o backend está respondendo:

```bash
curl http://localhost:30500/health
# Resposta esperada: {"status":"ok"}
```

---

## 🎮 Como Jogar

### Criar um jogo (Maker)

1. Abra http://localhost:30080
2. Clique em **Maker**
3. Digite uma palavra secreta (exemplo: `kubernetes`)
4. Clique em **Create Game**
5. Copie o `game_id` gerado

### Adivinhar a senha (Breaker)

1. Clique em **Breaker**
2. Cole o `game_id`
3. Digite sua tentativa e clique em **Submit Guess**
4. O sistema mostra quantas letras estão corretas e quantas estão na posição certa

---

## 🔍 Verificações

```bash
# Pods
kubectl get pods -n guess-game

# Serviços
kubectl get svc -n guess-game

# HPA (autoscaler do backend)
kubectl get hpa -n guess-game

# Logs do backend
kubectl logs -l app=backend -n guess-game

# Teste direto do backend
curl http://localhost:30500/health
# Resposta esperada: {"status":"ok"}
```

---

## 🔧 Troubleshooting

### kubectl não conecta ao cluster (Windows)

O k3d no Windows registra o endereço `host.docker.internal` no kubeconfig, que pode não resolver corretamente. Os scripts de deploy corrigem isso automaticamente. Se precisar corrigir manualmente, use o comando abaixo — ele substitui o kubeconfig inteiro, incluindo o certificado do cluster atual:

```powershell
k3d kubeconfig get guess-cluster | Out-String | ForEach-Object { $_ -replace 'https://host\.docker\.internal:(\d+)', 'https://127.0.0.1:$1' } | Set-Content "$env:USERPROFILE\.kube\config" -Encoding UTF8
```

### Pods não iniciam

```bash
kubectl describe pod <NOME_DO_POD> -n guess-game
kubectl logs <NOME_DO_POD> -n guess-game
```

### Postgres com erro de volume

```bash
kubectl delete pvc postgres-pvc -n guess-game
kubectl delete pod -l app=postgres -n guess-game
```

### Frontend não carrega

```bash
kubectl rollout restart deployment/frontend -n guess-game
```

### HPA com `cpu: <unknown>`

Após o deploy, o HPA pode exibir `cpu: <unknown>` por alguns minutos. Isso acontece porque o metrics-server do K3D ainda está inicializando. Aguarde e verifique novamente:

```bash
kubectl get hpa -n guess-game
```

Se continuar indefinidamente, verifique se o metrics-server está rodando:

```bash
kubectl get pods -n kube-system | grep metrics-server
```

---

## 🗑️ Remover o ambiente

```bash
k3d cluster delete guess-cluster
```

Para remover apenas o Helm release (sem deletar o cluster):

```bash
helm uninstall guess-game -n guess-game
```

---

## 📦 Componentes Kubernetes

| Componente | Descrição |
|---|---|
| **Namespace** `guess-game` | Isola todos os recursos do projeto |
| **Deployment** `backend` | Aplicação Flask com 2 réplicas iniciais |
| **Deployment** `frontend` | Interface React servida via NGINX |
| **Deployment** `postgres` | Banco de dados PostgreSQL 15 |
| **Service** `backend` | NodePort 30500 — API acessível externamente |
| **Service** `frontend` | NodePort 30080 — Interface web |
| **Service** `postgres` | ClusterIP 5432 — Interno apenas |
| **HPA** `backend-hpa` | Escala backend de 2 a 5 réplicas quando CPU > 70% |
| **PVC** `postgres-pvc` | Volume persistente de 1Gi para o banco |
| **ConfigMap** `backend-config` | Variáveis de ambiente do backend |
| **Secret** `postgres-secret` | Credenciais do PostgreSQL |

---

## 📁 Estrutura do Projeto

```
guess_game/
├── k8s/                           # Manifestos Kubernetes
│   ├── namespace.yaml
│   ├── postgres-secret.yaml
│   ├── postgres-pvc.yaml
│   ├── postgres-deployment.yaml
│   ├── backend-configmap.yaml
│   ├── backend-deployment.yaml
│   ├── backend-hpa.yaml
│   ├── frontend-deployment.yaml
│   ├── deploy.ps1                 # Deploy via kubectl (Windows)
│   ├── deploy.sh                  # Deploy via kubectl (Linux/macOS)
│   ├── deploy-helm.ps1            # Deploy via Helm (Windows)
│   └── helm/
│       └── guess-game/            # Helm Chart
│           ├── Chart.yaml
│           ├── values.yaml        # Valores configuráveis
│           └── templates/
│               ├── namespace.yaml
│               ├── postgres-secret.yaml
│               ├── postgres-pvc.yaml
│               ├── postgres-deployment.yaml
│               ├── backend-configmap.yaml
│               ├── backend-deployment.yaml
│               ├── backend-hpa.yaml
│               └── frontend-deployment.yaml
├── frontend/                      # Código React
├── guess/                         # Código Flask
├── repository/                    # Camada de dados
├── Dockerfile.backend
├── Dockerfile.frontend
├── requirements.txt
└── README.md
```

---

## 🎯 Arquitetura

- **Frontend (React/NGINX):** Interface web na porta 30080
- **Backend (Flask):** API REST na porta 30500, escala automaticamente via HPA
- **PostgreSQL:** Banco de dados com volume persistente, acessível apenas internamente pelo cluster
- **K3D:** Kubernetes local leve rodando dentro do Docker

---

## Considerações finais

As implementações visam utilizar conceitos importantes do Kubernetes, como Deployments, Services, Secrets, PersistentVolumeClaims, probes, definição de recursos e escalabilidade automática com HPA vistos na disciplina.

A proposta foi manter uma infraestrutura organizada, com componentes independentes e um processo de implantação que possa ser reproduzido por outra pessoa seguindo as instruções do README.

Com isso, a aplicação pode ser executada no K3D e no Helm utilizando as imagens já publicadas no Docker Hub e acessada diretamente pela porta disponibilizada pelo Frontend.

---

## 📄 Licença

MIT License
