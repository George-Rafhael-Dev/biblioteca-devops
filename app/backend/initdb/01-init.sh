#!/bin/bash
# Roda UMA vez, na criação do diretório de dados (o entrypoint oficial do Postgres cuida disso).
# Como cada pod/contêiner tem o próprio banco, é aqui que garantimos o mesmo ponto de partida
# em todas as réplicas: tabelas + usuário de demonstração + alguns livros.
#
# ATENÇÃO: o DDL abaixo precisa espelhar o initDb() do app.js.
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "${POSTGRES_USER}" --dbname "${POSTGRES_DB}" <<'SQL'
CREATE TABLE IF NOT EXISTS livros (
  id SERIAL PRIMARY KEY,
  titulo VARCHAR(255) NOT NULL,
  autor VARCHAR(255) NOT NULL,
  categoria VARCHAR(100),
  ano INT,
  disponivel BOOLEAN DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS usuarios (
  id SERIAL PRIMARY KEY,
  matricula VARCHAR(100) UNIQUE NOT NULL,
  senha_hash VARCHAR(255) NOT NULL
);

INSERT INTO livros (titulo, autor, categoria, ano) VALUES
  ('Dom Casmurro', 'Machado de Assis', 'Romance', 1899),
  ('O Cortiço', 'Aluísio Azevedo', 'Romance', 1890),
  ('Clean Code', 'Robert C. Martin', 'Tecnologia', 2008);
SQL

# Usuário de demonstração: credenciais vêm do ambiente (Secret no Kubernetes), nunca do código.
# O hash é gerado com o mesmo bcryptjs da API, então o /login aceita normalmente.
if [ -n "${SEED_MATRICULA:-}" ] && [ -n "${SEED_SENHA:-}" ]; then
  HASH="$(cd /app && node -e "process.stdout.write(require('bcryptjs').hashSync(process.env.SEED_SENHA, 10))")"
  psql -v ON_ERROR_STOP=1 -v matricula="${SEED_MATRICULA}" -v hash="${HASH}" \
       --username "${POSTGRES_USER}" --dbname "${POSTGRES_DB}" <<'SQL'
INSERT INTO usuarios (matricula, senha_hash) VALUES (:'matricula', :'hash')
ON CONFLICT (matricula) DO NOTHING;
SQL
  echo "[initdb] usuário de demonstração criado"
fi
