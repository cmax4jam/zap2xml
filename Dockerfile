# Compiles the bundle. Runs on the builder's own architecture: the output is
# plain JavaScript, so it is the same for every target platform.
FROM --platform=$BUILDPLATFORM node:26-alpine3.24 AS build

WORKDIR /src

COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts

COPY tsconfig.json rollup.config.ts entrypoint.sh ./
COPY src/ src/
RUN npm run build

# The code lives in a root-owned directory. /app is only the working directory,
# writable by the runtime user because the default output is /app/xmltv.xml. The
# link keeps "docker exec ... node dist/index.js" working.
RUN mkdir -p /rootfs/app /rootfs/opt/zap2xml \
  && cp -r dist package.json /rootfs/opt/zap2xml/ \
  && sed 's/\r$//' entrypoint.sh > /rootfs/opt/zap2xml/entrypoint.sh \
  && chmod 755 /rootfs/opt/zap2xml/entrypoint.sh \
  && ln -s /opt/zap2xml/dist /rootfs/app/dist \
  && chown 1000:1000 /rootfs/app

FROM node:26-alpine3.24 AS node

# Only the Node.js binary and its libraries on top of plain Alpine: no npm,
# yarn or devDependencies. Keep this stage free of RUN so that other
# architectures build without emulation.
FROM alpine:3.24

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/lib/libstdc++.so.6* /usr/lib/libgcc_s.so.1 /usr/lib/libatomic.so.1* /usr/lib/
COPY --from=build /rootfs/ /

ENV NODE_ENV=production

WORKDIR /app
USER 1000:1000

ENTRYPOINT ["/opt/zap2xml/entrypoint.sh"]
