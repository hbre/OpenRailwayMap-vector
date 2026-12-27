#!/usr/bin/env python3
"""Lists the packages in an image with their versions, licenses and source code locations as CSV.

Usage: package-list.py <image> [<platform>]. The image is not started, only its file system is read.
Env: CONTAINER_ENGINE (docker or podman, default docker).
"""
import csv
import email
import json
import os
import re
import subprocess
import sys
import tarfile

ENGINE = os.environ.get('CONTAINER_ENGINE', 'docker')


def run(*args):
    return subprocess.run([ENGINE, *args], check=True, stdout=subprocess.PIPE, text=True).stdout.strip()


def paragraphs(text):
    for block in re.split(r'\n\s*\n', text):
        if block.strip():
            yield block


def debian(text, distribution):
    for block in paragraphs(text):
        fields = dict(re.findall(r'^([A-Za-z-]+): *(.*)$', block, re.M))
        if not fields.get('Status', 'install ok installed').endswith(' installed'):
            continue
        name, version = fields['Package'], fields['Version']
        source = re.match(r'(\S+)(?: \((.+)\))?', fields.get('Source', name))
        source_name, source_version = source.group(1), source.group(2) or version
        if 'pgdg' in version:
            prefix = source_name[:4] if source_name.startswith('lib') else source_name[0]
            url = f'https://apt.postgresql.org/pub/repos/apt/pool/main/{prefix}/{source_name}/'
        elif distribution == 'ubuntu':
            url = f'https://launchpad.net/ubuntu/+source/{source_name}/{source_version}'
        else:
            url = f'https://snapshot.debian.org/package/{source_name}/{source_version}/'
        yield distribution, name, version, f'/usr/share/doc/{name}/copyright', f'{source_name} {source_version}', url


def alpine(text):
    for block in paragraphs(text):
        fields = dict(re.findall(r'^([A-Za-z]):(.*)$', block, re.M))
        name, version, origin = fields['P'], fields['V'], fields.get('o', fields['P'])
        if name.startswith('.'):
            continue  # Virtual package of the image build
        if origin.startswith('nginx'):
            url = 'https://github.com/nginx/pkg-oss'
        else:
            url = f'https://gitlab.alpinelinux.org/alpine/aports/-/tree/{fields.get("c", "master")}'
        yield 'alpine', name, version, fields.get('L', ''), f'{origin} {version}', url


def python(text):
    metadata = email.message_from_string(text)
    name, version = metadata['Name'], metadata['Version']
    classifiers = [c.split(' :: ')[-1] for c in metadata.get_all('Classifier', []) if c.startswith('License')]
    license_name = metadata['License-Expression'] or ', '.join(classifiers) or (metadata['License'] or '').split('\n')[0]
    return 'python', name, version, license_name, f'{name} {version}', f'https://pypi.org/project/{name}/{version}/#files'


def main():
    image, platform = sys.argv[1], sys.argv[2:3]
    options = ['--platform', platform[0]] if platform else []
    run('pull', '--quiet', *options, image)
    container = run('create', *options, '--entrypoint', '/none', image)
    try:
        env = json.loads(run('inspect', '--format', '{{json .Config.Env}}', container))
        files, metadata, binaries = {}, [], set()
        with subprocess.Popen([ENGINE, 'export', container], stdout=subprocess.PIPE) as process:
            with tarfile.open(fileobj=process.stdout, mode='r|') as archive:
                for member in archive:
                    path = member.name.removeprefix('./').lstrip('/')
                    if path in ('usr/local/bin/martin', 'usr/local/bin/gosu'):
                        binaries.add(os.path.basename(path))
                    if not member.isfile():
                        continue
                    if path in ('usr/lib/os-release', 'etc/os-release', 'var/lib/dpkg/status', 'lib/apk/db/installed', 'usr/lib/apk/db/installed'):
                        files[path] = archive.extractfile(member).read().decode()
                    elif re.fullmatch(r'usr/local/lib/python[^/]+/site-packages/[^/]+\.dist-info/METADATA', path):
                        metadata.append(archive.extractfile(member).read().decode())
        if process.returncode:
            raise RuntimeError(f'Export of {image} failed')
    finally:
        run('rm', container)

    release = files.get('usr/lib/os-release') or files.get('etc/os-release', '')
    distribution = re.search(r'^ID="?([a-z]+)', release, re.M).group(1)
    variables = dict(e.split('=', 1) for e in env)
    rows = []
    if 'var/lib/dpkg/status' in files:
        rows += debian(files['var/lib/dpkg/status'], distribution)
    for path in ('lib/apk/db/installed', 'usr/lib/apk/db/installed'):
        if path in files:
            rows += alpine(files[path])
    rows += [python(m) for m in metadata]
    if 'PYTHON_VERSION' in variables:
        version = variables['PYTHON_VERSION']
        rows.append(('binary', 'python', version, 'PSF-2.0', f'Python {version}', f'https://www.python.org/ftp/python/{version}/'))
    if 'gosu' in binaries:
        version = variables.get('GOSU_VERSION', '')
        rows.append(('binary', 'gosu', version, 'Apache-2.0', f'gosu {version}', f'https://github.com/tianon/gosu/tree/{version}'))
    if 'martin' in binaries:
        with open('martin.Dockerfile', encoding='utf-8') as file:
            version = re.search(r'^FROM \S+/martin:([^@\s]+)', file.read(), re.M).group(1)
        rows.append(('binary', 'martin', version, 'MIT OR Apache-2.0', f'martin {version}', f'https://github.com/maplibre/martin/tree/martin-v{version}'))
    if not rows:
        raise RuntimeError(f'No packages found in {image}')

    writer = csv.writer(sys.stdout, lineterminator='\n')
    writer.writerow(('type', 'package', 'version', 'license', 'source', 'source location'))
    writer.writerows(sorted(set(rows)))


if __name__ == '__main__':
    main()
