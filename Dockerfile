# Compiles the bundle. Runs on the builder's own architecture: the output is
# plain JavaScript, so it is the same for every target platform.
FROM --platform=$BUILDPLATFORM node:26-alpine3.24 AS build

WORKDIR /src

COPY package.json package-lock.json ./
RUN npm ci --ignore-scripts

COPY tsconfig.json rollup.config.ts entrypoint.sh ./
COPY src/ src/
RUN npm run build

# Lay out /app: the directory is writable by the runtime user (the default
# output is /app/xmltv.xml), the code in it is owned by root.
RUN mkdir -p /rootfs/app \
  && cp -r dist package.json /rootfs/app/ \
  && sed 's/\r$//' entrypoint.sh > /rootfs/app/entrypoint.sh \
  && chmod 755 /rootfs/app/entrypoint.sh \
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

ENTRYPOINT ["/app/entrypoint.sh"]
