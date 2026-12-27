FROM node:24-alpine@sha256:a34ab6d7f6f4813f4d0c5469d74685604b962fbdbf5793a7bc7b4998ecb867c8 AS build-yaml

WORKDIR /build

RUN npm install yaml@2.8.1

FROM build-yaml AS build-licenses

RUN apk add --no-cache spdx-licenses-text

FROM build-yaml AS build-features

RUN --mount=type=bind,source=api/features.mjs,target=features.mjs \
  --mount=type=bind,source=features,target=features \
  node /build/features.mjs \
    > /build/features.json

FROM python:3-alpine@sha256:dd4d2bd5b53d9b25a51da13addf2be586beebd5387e289e798e4083d94ca837a

RUN apk add --no-cache \
        curl \
    && python3 -m pip install --no-cache-dir --no-color --no-python-version-warning --disable-pip-version-check --break-system-packages \
        fastapi[standard] \
        asyncpg \
        httpx

COPY COPYING NOTICE licenses/SOURCES.md /licenses/
RUN --mount=type=bind,from=build-licenses,source=/usr/share/spdx/text,target=/tmp/spdx \
  --mount=type=bind,source=licenses/alpine-licenses.sh,target=/tmp/alpine-licenses.sh \
  /tmp/alpine-licenses.sh /tmp/spdx /licenses/alpine

WORKDIR /app
COPY --from=build-features /build/features.json static/features.json
COPY api/openrailwaymap_api openrailwaymap_api
COPY api/api.py api.py

HEALTHCHECK --interval=5s --timeout=3s --start-period=30s \
  CMD curl --fail --silent --noproxy '*' "localhost:$PORT/api/status"

CMD ["ash", "-c", "fastapi run api.py --port \"$PORT\" --host \"$HOST\""]
