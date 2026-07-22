#!/usr/bin/env python3
# Outpost: verify all relative links in *.md files point to existing files.
# Run by hand: python3 scripts/check-md-links.py
# Exit code 1 if any link is broken (prints the offenders).
import os
import re
import sys
import urllib.parse

root = sys.argv[1] if len(sys.argv) > 1 else '.'
bad = []
for dirpath, dirs, files in os.walk(root):
    dirs[:] = [d for d in dirs if d not in ('.git', 'node_modules')]
    for f in files:
        if not f.endswith('.md'):
            continue
        path = os.path.join(dirpath, f)
        text = open(path, encoding='utf-8').read()
        for m in re.finditer(r'\]\(([^)#\s]+?)(?:#[^)]*)?\)', text):
            target = m.group(1)
            if target.startswith(('http://', 'https://', 'mailto:', 'ssh://')):
                continue
            resolved = os.path.normpath(
                os.path.join(dirpath, urllib.parse.unquote(target)))
            if not os.path.exists(resolved):
                bad.append(f'{path}: {target}')

if bad:
    print('BROKEN LINKS:')
    print('\n'.join(bad))
    sys.exit(1)
print('all relative md links OK')
