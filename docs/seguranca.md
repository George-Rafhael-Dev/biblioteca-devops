# Segurança e DevSecOps

## Medidas aplicadas

1. **Hash de senha (bcrypt)** — senhas nunca são armazenadas em texto puro; `bcrypt.hash()` no cadastro, `bcrypt.compare()` no login.
2. **Autenticação via JWT** — rotas de escrita (`POST`/`PUT`/`DELETE /livros`) exigem token válido (`autenticarToken`). Apenas leitura é pública.
3. **Queries parametrizadas** — todo acesso ao PostgreSQL usa `$1, $2...` em vez de concatenar string, prevenindo SQL Injection.
4. **Validação de entrada** — campos obrigatórios (matrícula, senha, título, autor) e senha mínima de 6 caracteres, validados antes de gravar no banco.
5. **Segredos fora do código-fonte** — `JWT_SECRET` e credenciais do banco ficam em `terraform.tfvars`/`.env`, nunca hardcoded, ambos no `.gitignore`. No Kubernetes, ficam em um `Secret` criado com `kubectl` (nunca versionado).
6. **Menor privilégio de rede** — o PostgreSQL escuta apenas em `127.0.0.1` dentro do contêiner (nenhum outro contêiner/pod o alcança) e não publica porta no host. Só a porta 80 (Nginx) é exposta; a API (3000) é acessível apenas via proxy `/api/*`. A API roda como usuário sem privilégios (`app`).
7. **`.dockerignore`** — impede que `Dockerfile`, `.git` e `*.md` sejam copiados pra dentro da imagem.

## Confidencialidade
Hash irreversível de senha (1), segredos fora do versionamento (5), banco acessível só dentro do contêiner (6).

## Integridade
Queries parametrizadas (3), validação de campos obrigatórios (4), constraint `UNIQUE` na matrícula (nível de banco), e escrita só permitida com autenticação (2).

## Disponibilidade
`restart: unless-stopped` nos containers, volume dedicado (`biblioteca-pgdata`) preservando dados entre recriações no Docker, apenas a porta 80 publicada. No Kubernetes: 2 réplicas, `readinessProbe`/`livenessProbe` e recriação automática de pods.

## Limitação conhecida
`JWT_SECRET` tem um valor padrão hardcoded como fallback (`|| 'chave_padrao_seguranca'`), usado só se a variável de ambiente não for definida — o que nunca ocorre em prática, já que `terraform.tfvars`/`.env` sempre a definem. O ideal seria a aplicação falhar ao iniciar sem essa variável, em vez de usar um valor previsível.

## Fora do escopo atual
CORS liberado para qualquer origem (`cors()` sem restrição) — aceitável para demonstração local; em produção seria restringido a domínios específicos.

## Limitação conhecida: tudo dentro de um único contêiner
Por exigência da atividade, Nginx, API e PostgreSQL rodam no mesmo contêiner. No Kubernetes isso significa que **cada réplica tem o seu próprio banco, com dados efêmeros** (`emptyDir`): o que é cadastrado em um pod não existe nos outros e some se o pod for recriado. Um `initdb` cria tabelas, livros de exemplo e (opcionalmente) um usuário de demonstração, para todas as réplicas começarem iguais. Em produção, o banco ficaria separado (StatefulSet com volume persistente ou banco gerenciado) e a API continuaria sem estado.
