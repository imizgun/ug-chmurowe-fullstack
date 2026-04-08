# Global build arguments
ARG BUILD_DATE
ARG VERSION
ARG NODE_ENV=production

# Stage 1: deps — install all dependencies (including devDependencies for build)
FROM node:18-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm install

# Stage 2: build — compile React app
FROM node:18-alpine AS build
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# Stage 3: production — nginx with only the compiled build output
FROM nginx:alpine AS production
ARG BUILD_DATE
ARG VERSION
COPY --from=build /app/build /usr/share/nginx/html
COPY nginx.conf /etc/nginx/nginx.conf
LABEL org.opencontainers.image.created=$BUILD_DATE \
      org.opencontainers.image.version=$VERSION \
      org.opencontainers.image.title="product-frontend"
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/ || exit 1
USER nginx
CMD ["nginx", "-g", "daemon off;"]
