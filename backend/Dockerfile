# Stage 1: builder — все зависимости (включая devDeps) + тесты
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm test

# Stage 2: runner — только production артефакты, без devDeps и npm-кэша
FROM node:18-alpine AS runner
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY --from=builder /app/index.js ./
RUN mkdir -p /app/logs && chown node:node /app/logs
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -qO- http://127.0.0.1:${BACKEND_PORT:-3000}/health || exit 1
USER node
CMD ["node", "index.js"]
