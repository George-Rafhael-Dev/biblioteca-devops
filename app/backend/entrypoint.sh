#!/bin/bash
# Sobe PostgreSQL + API + Nginx no MESMO contêiner (requisito da atividade).
# Contêiner normalmente tem 1 processo; aqui este script faz o papel de supervisor:
#   - inicia o banco, espera ficar pronto, inicia a API e depois o Nginx;
#   - repassa SIGTERM (kubectl delete pod / rollout) a todos, com shutdown limpo;
#   - se qualquer um morrer, encerra tudo para o Kubernetes recriar o contêiner.
set -euo pipefail

: "${DB_PASSWORD:?defina DB_PASSWORD}"
: "${JWT_SECRET:?defina JWT_SECRET}"

# Um único conjunto de variáveis serve ao banco (POSTGRES_*) e à API (DB_*)
export POSTGRES_USER="${DB_USER:-postgres}"
export POSTGRES_PASSWORD="${DB_PASSWORD}"
export POSTGRES_DB="${DB_NAME:-biblioteca}"
export DB_USER="${POSTGRES_USER}" DB_NAME="${POSTGRES_DB}"
export DB_HOST=127.0.0.1 DB_PORT=5432

# 1) PostgreSQL pelo entrypoint oficial (initdb na 1ª vez), escutando só em loopback:
#    o banco não fica acessível a nenhum outro contêiner/pod.
docker-entrypoint.sh postgres -c listen_addresses=127.0.0.1 &
PG_PID=$!
API_PID=""
NGX_PID=""

parar_tudo() {
  [ -n "${NGX_PID}" ] && kill -TERM "${NGX_PID}" 2>/dev/null || true
  [ -n "${API_PID}" ] && kill -TERM "${API_PID}" 2>/dev/null || true
  kill -INT "${PG_PID}" 2>/dev/null || true   # SIGINT = "fast shutdown" do Postgres
  wait 2>/dev/null || true
}

trap 'echo "[entrypoint] sinal recebido, encerrando..."; parar_tudo; exit 0' TERM INT

# 2) Espera o banco aceitar conexões TCP (durante o initdb ele só usa socket unix)
until pg_isready -q -h 127.0.0.1 -p 5432 -U "${POSTGRES_USER}" -d "${POSTGRES_DB}"; do
  if ! kill -0 "${PG_PID}" 2>/dev/null; then
    echo "[entrypoint] PostgreSQL terminou antes de ficar pronto" >&2
    exit 1
  fi
  sleep 1
done
echo "[entrypoint] PostgreSQL pronto"

# 3) API como usuário sem privilégios (porta 3000, só interna)
su-exec app node /app/app.js &
API_PID=$!

# 4) Nginx em primeiro plano (porta 80): estáticos + proxy /api/* -> 127.0.0.1:3000
nginx -g 'daemon off;' &
NGX_PID=$!

# 5) Fica aqui até algum dos três morrer (wait -n) ou chegar um sinal
set +e
wait -n
codigo=$?
set -e
echo "[entrypoint] um processo terminou (código ${codigo}); encerrando o contêiner" >&2
parar_tudo
exit $(( codigo == 0 ? 1 : codigo ))
