# Global build arguments
ARG BUILD_DATE
ARG VERSION
ARG NODE_ENV=production

# Stage 1: deps — install only production dependencies
FROM node:18-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm install --production

# Stage 2: test — install devDependencies on top and run tests
FROM deps AS test
RUN npm install
COPY . .
RUN npm test

# Stage 3: production — minimal final image, copied only from deps (no devDeps, no test files)
FROM node:18-alpine AS production
ARG BUILD_DATE
ARG VERSION
ARG NODE_ENV=production
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY index.js ./
COPY package*.json ./
RUN mkdir -p /app/logs && chown node:node /app/logs
LABEL org.opencontainers.image.created=$BUILD_DATE \
      org.opencontainers.image.version=$VERSION \
      org.opencontainers.image.title="product-backend"
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -qO- http://127.0.0.1:${PORT:-3000}/health || exit 1
USER node
CMD ["node", "index.js"]
