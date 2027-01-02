FROM node:24-alpine@sha256:a34ab6d7f6f4813f4d0c5469d74685604b962fbdbf5793a7bc7b4998ecb867c8 AS build-yaml

WORKDIR /build

RUN npm install yaml@2.8.1

FROM build-yaml AS build-licenses

RUN apk add --no-cache spdx-licenses-text

FROM build-yaml AS build-styles

RUN --mount=type=bind,source=proxy/js/styles.mjs,target=styles.mjs \
  --mount=type=bind,source=features,target=features \
  node /build/styles.mjs \
    > /build/style.json

FROM build-yaml AS build-legend

RUN --mount=type=bind,source=proxy/js/legend.mjs,target=legend.mjs \
  --mount=type=bind,source=features,target=features \
  node /build/legend.mjs \
    > /build/legend.json

FROM build-yaml AS build-taginfo

RUN npm install chroma-js@3.1.2

RUN --mount=type=bind,source=proxy,target=proxy \
  --mount=type=bind,source=features,target=features \
  node proxy/js/taginfo.mjs \
    > /build/taginfo.json

FROM python:3-alpine@sha256:dd4d2bd5b53d9b25a51da13addf2be586beebd5387e289e798e4083d94ca837a AS build-preset

RUN apk add --no-cache zip

RUN pip install --no-cache-dir \
  pyyaml \
  yattag

WORKDIR /build

ARG PRESET_VERSION
RUN --mount=type=bind,source=proxy/preset.py,target=preset.py \
  --mount=type=bind,source=features,target=features \
  python preset.py \
    > preset.xml

RUN --mount=type=bind,source=symbols,target=symbols \
  zip -o /build/preset.zip -r -q \
    symbols \
    preset.xml

FROM nginx:1-alpine@sha256:0563c36f94a6d3ec3584161b77859f740f7e20b4853f52c796a864ce6908e8ea

COPY proxy/script/with-news-hash.sh /with-news-hash.sh
COPY proxy/script/16-external-resources.envsh /docker-entrypoint.d/16-external-resources.envsh
COPY COPYING NOTICE licenses/SOURCES.md /licenses/
COPY proxy/licenses /licenses/web
COPY proxy/js/maplibre-gl-6.23.0/LICENSE.txt /licenses/web/maplibre-gl-LICENSE.txt
RUN --mount=type=bind,from=build-licenses,source=/usr/share/spdx/text,target=/tmp/spdx \
  --mount=type=bind,source=licenses/alpine-licenses.sh,target=/tmp/alpine-licenses.sh \
  /tmp/alpine-licenses.sh /tmp/spdx /licenses/alpine

COPY proxy/proxy.conf.template /etc/nginx/templates/proxy.conf.template
COPY proxy/error /etc/nginx/internal/error
COPY proxy/robots.txt /etc/nginx/public/robots.txt
COPY proxy/manifest.json /etc/nginx/public/manifest.json
COPY proxy/index.html /etc/nginx/public/index.html
COPY proxy/news.html /etc/nginx/public/news.html
COPY proxy/api /etc/nginx/public/api
COPY proxy/js /etc/nginx/public/js
COPY proxy/css /etc/nginx/public/css
COPY proxy/image /etc/nginx/public/image
COPY proxy/font /etc/nginx/public/font
COPY proxy/ssl /etc/nginx/ssl

COPY --from=build-styles \
  /build/style.json /etc/nginx/public/style.json

COPY --from=build-legend \
  /build/legend.json /etc/nginx/public/legend.json

COPY --from=build-taginfo \
  /build/taginfo.json /etc/nginx/public/taginfo.json

COPY --from=build-preset \
  /build/preset.zip /etc/nginx/public/preset.zip

# No external resources by default
ENV PUBLIC_PROTOCOL=http \
  PUBLIC_HOST=localhost:8000 \
  TILES_UPSTREAM=martin:3000 \
  API_UPSTREAM=api:5000 \
  NGINX_CACHE_TTL=3600 \
  CLIENT_CACHE_TTL_ASSETS_FRESH=0 \
  CLIENT_CACHE_TTL_ASSETS_STALE=0 \
  CLIENT_CACHE_TTL_API_FRESH=0 \
  CLIENT_CACHE_TTL_API_STALE=0 \
  CLIENT_CACHE_TTL_TILES_FRESH=0 \
  CLIENT_CACHE_TTL_TILES_STALE=0 \
  CLIENT_CACHE_TTL_NOT_FOUND=0

HEALTHCHECK --interval=5s --timeout=3s --start-period=10s \
  CMD ["wget", "-q", "-Y", "off", "-O", "/dev/null", "http://127.0.0.1:8000/config.js"]

ENTRYPOINT ["/with-news-hash.sh"]
CMD ["nginx", "-g", "daemon off;"]
