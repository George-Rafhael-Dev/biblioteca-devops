# Sistema da Biblioteca

Sistema de Biblioteca desenvolvido como um MVP para demonstrar a aplicação de práticas **DevOps** e de **Gerência de Configuração**. Sua stack de tecnologia utiliza **Docker, Terraform, Ansible, PostgreSQL, Node.js, Express, Nginx e JWT**.

### Integrantes
* [Luiz](https://github.com/luizsen4) - Desenvolvedor 
* [George Rafhael](https://github.com/George-Rafhael-Dev) - Desenvolvedor DevO

## Arquitetura

```mermaid
graph TD
    Usuario[Usuário] -->|":8090 → :80"| Nginx
    subgraph Container[Contêiner único]
        Nginx[Nginx - frontend] -->|"/api/* → 127.0.0.1:3000"| API[API Node.js]
        API --> DB[(PostgreSQL)]
    end
```

Tudo roda em **um único contêiner**: Nginx (arquivos estáticos do frontend), API (Node.js/Express) e PostgreSQL, iniciados por um script supervisor (`app/backend/entrypoint.sh`). Só a porta 80 é a entrada: o Nginx serve as telas e encaminha `/api/*` para a API em `127.0.0.1:3000` (mesma origem, sem CORS). A API (3000) e o banco (5432, só em `127.0.0.1`) não são acessíveis de fora.

## Infraestrutura

```mermaid
graph
    A[Codigo-fonte] --> B[Git / GitHub]
    B --> C[terraform apply]
    C --> D[Docker: contêiner único]
    D --> F[Nginx + API Node.js + PostgreSQL]
    D --> H[Ansible: validacao automatica]
    F --> I[Usuario]
```

Terraform constrói a imagem e cria o contêiner → Docker executa a aplicação (Nginx + API + PostgreSQL) → Ansible valida o ambiente. Não existe servidor remoto neste fluxo.

Para o fluxo em Kubernetes (imagens no GHCR → Deployment/Service), veja [docs/kubernetes.md](./docs/kubernetes.md).

## Pré-requisitos

- Docker Desktop com WSL2 (se for no Windows)
- Terraform e Ansible

Verifique com `docker --version`, `terraform --version`, `ansible --version`.

## Configuração

Preencha `.env` (raiz, usado pelo Docker Compose) ou `terraform/terraform.tfvars` (usado pelo Terraform) com as credenciais do banco e o `JWT_SECRET`. Nenhum dos dois é versionado — veja `.gitignore`, `.env.example` e `terraform/terraform.tfvars.example`.  
As dependências do backend (`npm ci`) são instaladas dentro da imagem — não precisa de Node instalado localmente.  
Ao executar os comandos de uma das opções abaixo, cria-se a imagem única, o contêiner `biblioteca` (Nginx + API + PostgreSQL) e o volume do Postgres.  
Opcional: `SEED_MATRICULA` e `SEED_SENHA` criam um usuário de demonstração na 1ª inicialização do banco.

## Opção A — Docker Compose

```bash
docker compose up -d --build
```
ou
## Opção B — Terraform (IaC)

```bash
cd terraform
terraform init
terraform apply
```

## Validação com Ansible

```bash
cd ansible
ansible-playbook -i inventory.ini instalar-biblioteca.yml
```

Roda contra `localhost` (`ansible_connection=local`) — **não existe servidor remoto neste fluxo**. Verifica se o contêiner subiu e testa o frontend e a API.

## Acessar

- Frontend: `http://localhost:8090/login.html`
- API: `http://localhost:8090/api` (pelo proxy do Nginx; a porta 3000 não é publicada)

O PostgreSQL **não** é exposto ao host — escuta só dentro do contêiner. Para consultar: `docker exec -it biblioteca psql -U <DB_USER> -d <DB_NAME>`.

## Opção C — Kubernetes

Resumo (passo a passo, evidências e roteiro de escala/rollback em [docs/kubernetes.md](./docs/kubernetes.md)):

```bash
kubectl create secret generic biblioteca-secret \
  --from-literal=DB_PASSWORD='...' --from-literal=JWT_SECRET='...'
kubectl apply -f k8s/service.yaml -f k8s/deployment.yaml
kubectl port-forward svc/biblioteca 8090:80   # http://localhost:8090/login.html
```

## Parar / destruir

```bash
docker compose down       # se usou Docker Compose (-v apaga também os dados do banco)
terraform destroy         # se usou Terraform
kubectl delete -f k8s/    # se usou Kubernetes
```

## Documentação adicional

- [Relatório de Execução - Sprint](./docs/sprint.md)
- `docs/API biblioteca.postman_collection.json` — Collection do Postman
- `docs/seguranca.md` — medidas de segurança e DevSecOps
- [docs/kubernetes.md](./docs/kubernetes.md) — implantação, escalabilidade, recuperação e rollback no Kubernetes