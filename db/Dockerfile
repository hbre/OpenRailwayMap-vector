# PostGIS is installed from the PostgreSQL package repository, which is configured in the base image.
# These packages are available for both amd64 and arm64, unlike the image postgis/postgis.
FROM postgres:19-trixie

RUN apt-get update \
  && apt-get install -y --no-install-recommends "postgresql-$PG_MAJOR-postgis-3" \
  && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /data/postgresql && chown postgres:postgres /data/postgresql
USER postgres

COPY COPYING NOTICE licenses/SOURCES.md /licenses/
COPY db/tune-postgis.sh /docker-entrypoint-initdb.d/tune-postgis.sh
COPY db/operators.sql /docker-entrypoint-initdb.d/operators.sql
COPY db/types.sql /docker-entrypoint-initdb.d/types.sql
COPY db/extensions.sql /docker-entrypoint-initdb.d/extensions.sql

HEALTHCHECK --interval=5s --timeout=5s --retries=3 --start-period=1m --start-interval=1s \
  CMD ["psql", "-h", "127.0.0.1", "-U", "postgres", "-d", "gis", "-c", "SELECT st_buffer(ST_SetSRID('POINT(0 0)'::GEOMETRY, 4326), 1)"]
