FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY worker.js ./
USER node
CMD ["node", "worker.js"]
