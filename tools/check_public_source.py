#!/usr/bin/env python3
"""Detect local artifacts and recognized secrets in project files."""
from __future__ import annotations

import argparse
import io
from pathlib import Path, PurePosixPath
import re
import subprocess
import tarfile
import tempfile

SKIP = {'.git', '.dart_tool', '.gradle', '.cxx', 'build', 'Pods', '__pycache__', '.symlinks'}
PRIVATE_NAMES = {'local.properties', 'key.properties', '.DS_Store', 'AGENTS.md', 'CLAUDE.md', 'Generated.xcconfig',
                 'flutter_export_environment.sh', '.env', '.env.local'}
PRIVATE_DIRS = {'.local-notes', '.local-samples', '.wrangler', 'node_modules', 'flutter_screenshots', 'xcuserdata'}
PRIVATE_SUFFIXES = {'.iml', '.jks', '.keystore', '.pem', '.key', '.p12', '.p7b', '.cer', '.csr', '.mobileprovision', '.log', '.apk', '.aab', '.hap', '.hsp', '.har', '.so', '.pyc'}
OCTET = r'(?:25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])'
# Verified literal examples in unmodified libmobi v0.12, not local build paths.
UPSTREAM_PATH_EXAMPLES = {
    'third_party/libmobi/src/read.c': '/'.join(('', 'home', 'me', 'test.mobi')),
    'third_party/libmobi/tools/README.md': '/'.join(('', 'Users', 'baf', 'src', 'libmobi', 'tools', '.libs', 'mobitool')),
}
# This DOI in the unmodified Apache Commons Math notice is not a host address.
# Only the complete, reviewed citation in this license file is exempt.
UPSTREAM_LICENSE_CITATIONS = {
    'assets/licenses/poi.txt': 'http://citeseerx.ist.psu.edu/viewdoc/download;?doi=' + '10.1.1.' + '173.1898&rep=rep1&type=pdf',
}
PATTERNS = {
    'host home path': re.compile(r'[/](?:Users|home)[/][A-Za-z0-9_.-]+[/]'),
    'GitHub credential': re.compile(r'(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,})'),
    'private key': re.compile(r'-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----'),
    'AWS access key': re.compile(r'AKIA[A-Z0-9]{16}'),
    'personal device selector': re.compile(r'adb\s+-s\s+[A-Z0-9]{12,}'),
    'private LAN address': re.compile(rf'\b(?:192[.]168[.]{OCTET}[.]{OCTET}|10[.]{OCTET}[.]{OCTET}[.]{OCTET})\b'),
}


def inspect(root: Path, files=None) -> list[str]:
    issues = []
    for file in sorted(root.rglob('*') if files is None else files):
        relative = file.relative_to(root)
        if files is None and any(part in SKIP for part in relative.parts):
            continue
        if file.is_symlink():
            issues.append(f'{relative}: symbolic link is not allowed in the public export')
            continue
        if not file.is_file():
            continue
        if file.name in PRIVATE_NAMES or file.name.startswith(('.env', '.dev.vars')) or file.suffix.lower() in PRIVATE_SUFFIXES or any(p in PRIVATE_DIRS for p in relative.parts):
            issues.append(f'{relative}: private or generated artifact')
            continue
        try:
            text = file.read_text(encoding='utf-8')
        except (UnicodeDecodeError, ValueError):
            continue
        for name, pattern in PATTERNS.items():
            scanned = text
            if name == 'host home path' and relative.as_posix() in UPSTREAM_PATH_EXAMPLES:
                scanned = scanned.replace(UPSTREAM_PATH_EXAMPLES[relative.as_posix()], '<upstream example>')
            if name == 'private LAN address' and relative.as_posix() in UPSTREAM_LICENSE_CITATIONS:
                scanned = scanned.replace(UPSTREAM_LICENSE_CITATIONS[relative.as_posix()], '<upstream citation>')
            if pattern.search(scanned):
                # Never echo the matching credential or user data into CI logs.
                issues.append(f'{relative}: {name}')
    return issues


def inspect_revision(root: Path, revision: str) -> list[str]:
    if not re.fullmatch(r'[0-9a-f]{40,64}', revision):
        return ['Invalid commit identity']
    archive = subprocess.check_output(['git', '-C', str(root), 'archive', revision])
    tracked = set(subprocess.check_output(['git', '-C', str(root), 'ls-tree', '-r', '--name-only', '-z', revision]).decode().split('\0')) - {''}
    with tempfile.TemporaryDirectory(prefix='source-check-') as directory:
        with tarfile.open(fileobj=io.BytesIO(archive)) as content:
            archived = {item.name for item in content.getmembers() if item.isfile()}
            if tracked != archived:
                return ['Commit archive does not contain every tracked source file']
            for item in content.getmembers():
                name = PurePosixPath(item.name)
                if name.is_absolute() or '..' in name.parts or not (item.isdir() or item.isfile()):
                    return ['Commit contains an unsupported archive entry']
                target = Path(directory).joinpath(*name.parts)
                if item.isdir():
                    target.mkdir(parents=True, exist_ok=True)
                else:
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(content.extractfile(item).read())
        return inspect(Path(directory), (Path(directory) / name for name in tracked))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path, nargs='?', default=Path(__file__).resolve().parent.parent)
    parser.add_argument('--revision', help='Inspect the exact committed tree')
    args = parser.parse_args()
    issues = inspect_revision(args.root.resolve(), args.revision) if args.revision else inspect(args.root.resolve())
    if issues:
        raise SystemExit('\n'.join(issues))
    print('Public source policy passed: no recognized credentials or private artifacts.')


if __name__ == '__main__':
    main()
