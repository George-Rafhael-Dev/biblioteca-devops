# Imagem ÚNICA: Nginx (frontend) + API Node.js + PostgreSQL no mesmo contêiner.
# Contexto de build: ./app  (docker build -f app/Dockerfile app)

# ---------- Estágio 1: dependências da API ----------
FROM node:22-alpine AS deps
WORKDIR /app
COPY backend/package*.json ./
RUN npm ci --omit=dev

# ---------- Estágio 2: PostgreSQL + Nginx + API ----------
FROM postgres:15-alpine

# libstdc++ é exigida pelo binário do Node; "app" é o usuário sem privilégios da API
RUN apk add --no-cache libstdc++ nginx \
 && addgroup -S app && adduser -S -G app app \
 && rm -f /etc/nginx/http.d/default.conf \
 && mkdir -p /run/nginx \
 && ln -sf /dev/stdout /var/log/nginx/access.log \
 && ln -sf /dev/stderr /var/log/nginx/error.log

# Só o binário do Node vem do estágio 1 (sem npm em runtime)
COPY --from=deps /usr/local/bin/node /usr/local/bin/node

# API
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY backend/package.json backend/app.js ./

# Frontend estático + proxy /api/* -> API em 127.0.0.1:3000
COPY frontend/nginx.conf /etc/nginx/http.d/default.conf
COPY frontend/*.html frontend/style.css frontend/script.js /usr/share/nginx/html/

# Scripts do PostgreSQL oficial: rodam só na 1ª inicialização do diretório de dados
COPY backend/initdb/ /docker-entrypoint-initdb.d/
COPY backend/entrypoint.sh /usr/local/bin/biblioteca-entrypoint.sh
RUN chmod +x /usr/local/bin/biblioteca-entrypoint.sh /docker-entrypoint-initdb.d/*.sh

# A versão é injetada no build (tag do Git) e exposta em GET /api/info
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION} \
    NODE_ENV=production \
    PORT=3000

# Só a porta 80 é a entrada; API (3000) e banco (5432) ficam internos ao contêiner
EXPOSE 80

ENTRYPOINT ["biblioteca-entrypoint.sh"]
