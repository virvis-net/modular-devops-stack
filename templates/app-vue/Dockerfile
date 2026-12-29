FROM node:26-alpine AS frontend-build

WORKDIR /app
COPY package*.json ./
RUN test -f package-lock.json && npm ci
COPY index.html vite.config.js ./
COPY src ./src
RUN npm run build

FROM mcr.microsoft.com/devcontainers/javascript-node:26-bookworm AS devcontainer

ARG UID=1000
ARG GID=1000
RUN candidate=2000; \
    while getent passwd "$candidate" >/dev/null || [ "$candidate" -eq "${UID}" ]; do candidate=$((candidate + 1)); done; \
    new_uid=$candidate; \
    candidate=2000; \
    while getent group "$candidate" >/dev/null || [ "$candidate" -eq "${GID}" ]; do candidate=$((candidate + 1)); done; \
    new_gid=$candidate; \
    groupmod -g "$new_gid" node \
    && usermod -u "$new_uid" -g "$new_gid" node \
    && chown -R "$new_uid:$new_gid" /home/node \
    && groupadd -g ${GID} devuser \
    && useradd -m -u ${UID} -g ${GID} -s /bin/bash devuser
USER devuser

FROM node:26-alpine AS runtime

ENV NODE_ENV=production \
    PORT=8080 \
    METRICS_PORT=9090
WORKDIR /app
COPY --from=frontend-build --chown=node:node /app/dist ./dist
COPY --chown=node:node server.mjs ./server.mjs
USER node
EXPOSE 8080 9090
CMD ["node", "server.mjs"]
