FROM node:18-alpine

WORKDIR /app

# Install dependencies first (cache-friendly layer)
COPY package*.json ./
RUN npm install --production

# Copy application source
COPY . .

EXPOSE 5000

CMD ["node", "server.js"]
