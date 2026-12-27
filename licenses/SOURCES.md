# Source code

The source code of OpenRailwayMap-vector in this image is available at
https://github.com/hbre/OpenRailwayMap-vector, in the commit of the image label
`org.opencontainers.image.revision`. The Dockerfiles in that commit show how the image is built.

The image also contains unmodified software of its base image and of installed packages, under
their own licenses. Every release has a list of these packages with their exact versions and the
location of their source code: https://github.com/hbre/OpenRailwayMap-vector/releases. Every image
also has an SBOM attestation.

| Packages | Source code | License texts in the image |
|---|---|---|
| Debian | https://snapshot.debian.org | `/usr/share/doc/<package>/copyright` |
| PostgreSQL and PostGIS | https://apt.postgresql.org/pub/repos/apt/pool/main/ and https://apt-archive.postgresql.org | `/usr/share/doc/<package>/copyright` |
| Ubuntu | https://launchpad.net/ubuntu | `/usr/share/doc/<package>/copyright` |
| Alpine | https://gitlab.alpinelinux.org/alpine/aports | `/licenses/alpine` |
| nginx | https://github.com/nginx/pkg-oss and https://nginx.org/en/download.html | `/usr/share/licenses` |
| Python | https://www.python.org/downloads/source/ | `/usr/local/lib/python3*/LICENSE.txt` |
| Python packages | https://pypi.org | `*.dist-info` in `site-packages` |
| Martin | https://github.com/maplibre/martin | `/licenses/martin` |

If the source code of a package is not available there, open an issue at
https://github.com/hbre/OpenRailwayMap-vector/issues.
