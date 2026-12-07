# Kubernetes — implantação, escala, recuperação e rollback

Um único contêiner (**Nginx + API + PostgreSQL**), um Deployment com 2 réplicas e um Service:

| Recurso | Função |
|---|---|
| `Deployment/biblioteca` | 2 pods; cada pod = 1 contêiner com frontend, API e banco (imagem `biblioteca`) |
| `Service/biblioteca` (NodePort 30080) | único ponto de entrada; balanceia entre os pods |

> **Dados:** cada pod da aplicação tem o seu próprio banco, efêmero. Um livro cadastrado aparece só no pod que o recebeu e some se esse pod morrer. O `initdb` garante o mesmo ponto de partida (tabelas, livros de exemplo e usuário de demonstração) em todas as réplicas. Veja `docs/seguranca.md`.

## Pré-requisitos

Cluster local (Docker Desktop → Settings → Kubernetes, ou kind/minikube) e `kubectl`.

```bash
kubectl get nodes
```

## Atividade 1 — Implantação

**1. Testar a imagem localmente** (1 contêiner)
```bash
docker compose up -d --build        # http://localhost:8090/login.html
docker compose down                 # (-v se quiser zerar o banco)
```

**2. Publicar no GHCR** — o `publish.yml` roda a cada tag `v*` e publica a imagem única com a tag e `latest`.
```bash
git tag v2.0.0
git push origin v2.0.0
```
Depois, em *Packages* → pacote `biblioteca` → *Package settings* → visibilidade **Public** (ou use `imagePullSecrets`).

**3. Criar o Secret (fora do Git) e implantar**
```bash
kubectl create secret generic biblioteca-secret \
  --from-literal=DB_PASSWORD='troque' \
  --from-literal=JWT_SECRET='troque' \
  --from-literal=SEED_MATRICULA='aluno' \
  --from-literal=SEED_SENHA='troque123'

kubectl apply -f k8s/service.yaml -f k8s/deployment.yaml
kubectl rollout status deployment/biblioteca
```

**4. Evidências**
```bash
kubectl get pods -o wide            # 2 pods (1 contêiner cada)
kubectl get deployments
kubectl get svc                     # Service criado
```

**5. Acessar**
```bash
kubectl port-forward svc/biblioteca 8090:80
```
- Navegador: `http://localhost:8090/login.html` (entre com `SEED_MATRICULA`/`SEED_SENHA`).
- Balanceamento: cada requisição do Nginx à API cai em um pod diferente.
```bash
for i in $(seq 8); do curl -s localhost:8090/api/info; echo; done   # "instancia" alterna entre os pods
```

## Atividade 2 — Escala, recuperação e atualização

**Estado atual**
```bash
kubectl get deployments,pods
```

**Escalar de 2 para 4 e voltar**
```bash
kubectl scale deployment biblioteca --replicas=4
kubectl get pods -w                 # novos pods: ContainerCreating -> Running (Ctrl+C)
kubectl scale deployment biblioteca --replicas=2
kubectl get pods
```

**Recuperação automática**
```bash
kubectl get pods
kubectl delete pod <nome-de-um-pod>
kubectl get pods -w                 # o ReplicaSet cria outro para voltar a 2
```

**Nova versão** — faça uma alteração pequena e visível (ex.: texto do título em `app/frontend/livros.html`), depois:
```bash
git commit -am "feat: ajuste visual"
git tag v2.1.0
git push origin develop v2.1.0      # aguarde o publish.yml terminar na aba Actions

kubectl set image deployment/biblioteca biblioteca=ghcr.io/george-rafhael-dev/biblioteca:v2.1.0
kubectl annotate deployment/biblioteca kubernetes.io/change-cause="v2.1.0 - ajuste visual"
kubectl rollout status deployment/biblioteca
kubectl rollout history deployment/biblioteca
curl -s localhost:8090/api/info     # "versao": "v2.1.0"
```
O `RollingUpdate` (`maxSurge: 1`, `maxUnavailable: 0`) troca os pods um a um sem derrubar o serviço. Depois da troca, refaça o `port-forward` se ele tiver caído.

**Rollback**
```bash
kubectl rollout undo deployment/biblioteca
kubectl rollout status deployment/biblioteca
curl -s localhost:8090/api/info     # "versao": "v2.0.0"
```

## Limpeza
```bash
kubectl delete -f k8s/
kubectl delete secret biblioteca-secret
```
