#!/usr/bin/env python3
"""Store display-only battery threshold notes; never read or write hardware.

Identity must be a caller-supplied stable, unique battery identifier. It is
hashed before storage; a hash does not make a guessable identifier secret.
"""
import argparse
import fcntl
import hashlib
import json
import os
import tempfile
from pathlib import Path


def state_dir():
    root = os.environ.get('XDG_STATE_HOME', '')
    if not root or not os.path.isabs(root):
        root = str(Path.home() / '.local/state')
    return Path(root) / 'battery-threshold-annotations'


def identity_key(identity):
    if not isinstance(identity, str) or not identity.strip() or len(identity) > 1024 or any(ord(c) < 32 or ord(c) == 127 for c in identity):
        raise ValueError('A nonempty stable battery identity is required')
    return hashlib.sha256(identity.encode('utf-8')).hexdigest()


def validate(start, end):
    for value in (start, end):
        if value is not None and (type(value) is not int or not 0 <= value <= 100):
            raise ValueError('Thresholds must be integers between 0 and 100')
    if start is not None and end is not None and start >= end:
        raise ValueError('Start threshold must be less than end threshold')


def annotations(identity, *, update=False, start=None, end=None):
    """Return a note, or replace it when update=True; two None values remove it."""
    key = identity_key(identity)
    if update:
        validate(start, end)
    directory = state_dir()
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    lock_fd = os.open(directory / 'lock', os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    with os.fdopen(lock_fd, 'r+') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        path = directory / 'annotations.json'
        try:
            with path.open(encoding='utf-8') as file:
                data = json.load(file)
        except FileNotFoundError:
            data = {}
        if not isinstance(data, dict):
            raise ValueError('Invalid annotation state')  # noqa: TRY004 -- malformed stored data
        if not update:
            note = data.get(key)
            if note is not None:
                if not isinstance(note, dict) or set(note) != {'start', 'end'}:
                    raise ValueError('Invalid annotation state')
                validate(note['start'], note['end'])
            return note
        note = {'start': start, 'end': end} if start is not None or end is not None else None
        if note is None:
            data.pop(key, None)
        else:
            data[key] = note
        fd, tmp = tempfile.mkstemp(prefix='.annotations-', dir=directory)
        try:
            with os.fdopen(fd, 'w', encoding='utf-8') as file:
                json.dump(data, file, separators=(',', ':'), allow_nan=False)
                file.write('\n')
                file.flush()
                os.fsync(file.fileno())
            os.replace(tmp, path)
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
        return note


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('get', 'set', 'clear'))
    parser.add_argument('identity', help='stable, unique battery identifier (not a secret)')
    parser.add_argument('--start', type=int)
    parser.add_argument('--end', type=int)
    args = parser.parse_args()
    if args.action != 'set' and (args.start is not None or args.end is not None):
        parser.error('thresholds are only accepted with set')
    if args.action == 'set' and args.start is None and args.end is None:
        parser.error('set requires at least one threshold; use clear to remove')
    try:
        print(json.dumps(annotations(args.identity, update=args.action != 'get', start=args.start, end=args.end)))
    except (OSError, ValueError) as error:
        parser.exit(1, f'annotation error: {error}\n')


if __name__ == '__main__':
    main()
