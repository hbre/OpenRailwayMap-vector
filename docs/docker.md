# Running OpenRailwayMap with Docker

Use this to run your own OpenRailwayMap from the prebuilt images, optionally behind an HTTP proxy.

By default, nothing external is requested. The browser only connects to your server, and the containers do not connect to anything. Every external resource (background map, hill shade, historical data, images) has to be configured explicitly.

The images are built for `linux/amd64` and `linux/arm64`:

| Image | Purpose |
| --- | --- |
| `hbre/openrailwaymap-db` | PostgreSQL database with PostGIS |
| `hbre/openrailwaymap-import` | Downloads and imports the OpenStreetMap data |
| `hbre/openrailwaymap-martin` | Vector tile server |
| `hbre/openrailwaymap-api` | Search and feature details |
| `hbre/openrailwaymap-proxy` | Web server with the user interface |

The same images are available on GHCR as `ghcr.io/hbre/openrailwaymap-<image>`.

- `latest` follows the `main` branch. It is rebuilt every Monday with the latest nginx, Python, Debian and PostgreSQL 19 base images and packages, including PostGIS 3, and only published if the tests succeed. The version of Martin is fixed.
- `2026.12.0` and `2026.12` are releases. Set `ORM_VERSION` to pin a version.

## Quick start

Requires Docker with the Compose plugin.

```shell
mkdir openrailwaymap && cd openrailwaymap
curl -fLO https://raw.githubusercontent.com/hbre/OpenRailwayMap-vector/main/compose.yaml
curl -fL -o .env https://raw.githubusercontent.com/hbre/OpenRailwayMap-vector/main/.env.example
mkdir data
```

Edit `.env`:

- `PUBLIC_HOST`: the address users enter in their browser, including the port if it is not the default port, for example `railway.example.com` or `server:8000`.
- `OSM_DATA_URL`: the map data to download, for example an extract of [Geofabrik](https://download.geofabrik.de/). Alternatively, store the file yourself as `data/data.osm.pbf`.
- `HTTP_PROXY` and `HTTPS_PROXY`, if the server needs a proxy.

Start all services:

```shell
docker compose pull
docker compose up -d
docker compose logs -f import
```

The first start downloads and imports the data. The map is empty until the import has finished. The data is stored in the volume `db-data`, later starts do not import it again.

## HTTP proxy (optional)

If the server only has access to the internet through a proxy, set it in `.env`:

```shell
HTTP_PROXY=http://proxy.example.com:3128
HTTPS_PROXY=http://proxy.example.com:3128
```

It is used by the containers for:

| Request | Container | Enabled by |
| --- | --- | --- |
| Downloading map data | `import` | `OSM_DATA_URL` |
| Updating map data | `import` | running the command `update` |
| Metadata of images | `api` | `WIKIDATA_BASE_URL` |

It is **not** used for:

- **Pulling images.** This is done by the Docker daemon, which has [its own proxy configuration](https://docs.docker.com/engine/daemon/proxy/).
- **Resources loaded by the browser**, such as the background map. Browsers use the proxy configuration of the computer of the user.

If you override `NO_PROXY`, keep the names of the services: `localhost,127.0.0.1,db,api,martin,proxy`.

## External resources

All variables are empty by default, which disables the resource and hides its settings in the user interface. Check the usage policy of a provider before you enable it: you are responsible for the requests of your users.

| Variable | Loaded by | Description |
| --- | --- | --- |
| `BASEMAP_URL` | Browser | Background map. Tile URL with `{z}`, `{x}` and `{y}`, or the URL of a MapLibre style |
| `BASEMAP_TYPE` | | `raster` (default) or `vector` for a MapLibre style |
| `BASEMAP_ATTRIBUTION` | | Attribution of the background map, may contain HTML |
| `BASEMAP_EXTRA_ORIGINS` | Browser | Other origins used by a vector style, separated by spaces |
| `HILLSHADE_URL` | Browser | Elevation tiles compatible with [Mapterhorn](https://mapterhorn.com/) |
| `OPENHISTORICALMAP_URL` | Browser | Tiles of [OpenHistoricalMap](https://www.openhistoricalmap.org/), enables the date selection |
| `WIKIDATA_BASE_URL` | `api` container | Metadata of images. The IDs of viewed features are sent to this server |
| `WIKIDATA_USER_AGENT` | | Identifies your instance to Wikidata, by default with a link to this project. [Wikimedia asks for contact information](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy) |
| `WIKIMEDIA_THUMBNAIL_URL` | Browser | Images of features, also requires `WIKIDATA_BASE_URL` |
| `EXTERNAL_LINKS` | | `true` shows links and edit buttons for OpenStreetMap, Wikipedia and other websites |

See [`.env.example`](../.env.example) for example values. Apply changes with `docker compose up -d`.

For example, use your own [OpenFreeMap tile server](https://github.com/hbre/openfreemap) as background map:

```shell
BASEMAP_URL=https://tiles.example.com/styles/positron
BASEMAP_TYPE=vector
BASEMAP_ATTRIBUTION=OpenFreeMap © OpenMapTiles
```

### How requests are prevented

- The web server sends a `Content-Security-Policy` which only allows the browser to load resources from your server and the configured origins. Everything else is blocked, including resources which are added by future versions.
- Users cannot configure their own background map, and stored settings of earlier versions are ignored.
- The database and the tile server run in a network without access to the outside.
- Automated tests fail if the default configuration requests anything external.

Links in the attribution and the *About* and *News* windows remain available. They are only opened when clicked. The location button uses the location service of the browser, which may contact its vendor.

## Updating

New version of the software:

```shell
docker compose pull
docker compose up -d
```

If the release notes mention changes of the import, import the data again afterwards.

New map data, downloaded from `OSM_DATA_URL`:

```shell
docker compose run --rm import download
docker compose run --rm import import
```

Without `OSM_DATA_URL`, replace `data/data.osm.pbf`, delete `data/filtered/data.osm.pbf` and `data/filtered/data.osm.pbf.timestamp`, and run only the second command. The map is incomplete during the import. Nothing is updated automatically, use for example a cron job.

## HTTPS and reverse proxies

The web server listens on HTTP. To use HTTPS, put a reverse proxy in front of it, set `PUBLIC_PROTOCOL=https`, and set `PUBLIC_HOST` to the public host name. The map has to be served from the root of the host name, not from a path.

## Troubleshooting

- **The map is empty, and tiles return 403 or are blocked**: the address in the browser differs from `PUBLIC_HOST`.
- **The import is stopped**: the import needs memory, depending on the size of the region. Lower `OSM2PGSQL_NUMPROC`, or use a smaller extract.
- **A configured resource does not load**: the console of the browser shows which origin is blocked. Add origins used by a vector style to `BASEMAP_EXTRA_ORIGINS`.

## License

The images are a modified, unofficial version of [OpenRailwayMap-vector](https://github.com/hiddewie/OpenRailwayMap-vector), licensed under the [GPL-3.0 or later](../COPYING). The license files are in `/licenses` of every image. The label `org.opencontainers.image.revision` contains the commit of the source code in [this repository](https://github.com/hbre/OpenRailwayMap-vector).

The images also contain packages under other licenses. Every [release](https://github.com/hbre/OpenRailwayMap-vector/releases) has lists of the packages in each image, with their versions, licenses and source code locations. See [SOURCES.md](../licenses/SOURCES.md), also in `/licenses` of every image.

The map data is available under the [Open Database License](https://www.openstreetmap.org/copyright). Keep the attribution visible.
