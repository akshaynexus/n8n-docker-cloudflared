FROM docker.n8n.io/n8nio/n8n:latest

USER root

RUN npm install -g --prefix /usr/local axios lodash zod moment dayjs uuid

ENV NODE_PATH=/usr/local/lib/node_modules

USER node
