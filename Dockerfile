FROM docker.n8n.io/n8nio/n8n:latest

USER root

RUN cd /usr/local/lib/node_modules/n8n && \
    npm install axios lodash zod moment dayjs uuid

USER node
