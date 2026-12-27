"""Read only this item's NDJSON from WoW SavedVariables after /reload or logout.

Never executes SavedVariables Lua. Watch mode only reads changed files, deduplicates
logs by hash, and exits after a bounded duration. No addon or game settings writes.
"""
from pathlib import Path
import argparse
from datetime import datetime, timezone
import hashlib
import json
import re
import time

ROOT = Path(__file__).resolve().parents[1]
LOG_FIELD = re.compile(r'\["IG_PERF_LOG_V1"\]\s*=\s*("(?:\\[\s\S]|[^"\\])*")')


def decode_lua_string(token):
    out = []
    i = 1
    escapes = {'a': '\a', 'b': '\b', 'f': '\f', 'n': '\n', 'r': '\r', 't': '\t', 'v': '\v', '"': '"', "'": "'", '\\': '\\'}
    while i < len(token) - 1:
        if token[i] != '\\':
            out.append(token[i].encode('utf-8')); i += 1; continue
        i += 1
        ch = token[i]
        if ch.isascii() and ch.isdigit():
            end = i
            while end < min(i + 3, len(token) - 1) and token[end].isascii() and token[end].isdigit():
                end += 1
            value = int(token[i:end])
            if value > 255:
                raise ValueError('invalid Lua decimal escape')
            out.append(bytes([value])); i = end
        elif ch in '\r\n':
            if ch == '\r' and token[i+1:i+2] == '\n':
                i += 1
            out.append(b'\n'); i += 1
        elif ch in escapes:
            out.append(escapes[ch].encode('utf-8')); i += 1
        else:
            raise ValueError('unsupported Lua escape')
    return b''.join(out).decode('utf-8')


def extract_logs(source):
    for match in LOG_FIELD.finditer(source):
        if len(match[1]) > 260000:
            continue
        try:
            log = decode_lua_string(match[1])
            if len(log.encode('utf-8')) > 190000:
                continue
            records = [json.loads(line) for line in log.splitlines() if line.strip()]
            if not records or not isinstance(records[0], dict):
                continue
            header = records[0]
            if header.get('type') == 'run.start' and header.get('data', {}).get('gameId') == 'blender_studio':
                yield log
        except (ValueError, IndexError, TypeError, AttributeError):
            continue  # A concurrent game save can be incomplete; retry next change.


def collect(paths, output, stamps):
    copied = 0
    for path in paths:
        try:
            stat = path.stat()
            stamp = (stat.st_mtime_ns, stat.st_size)
            if stat.st_size > 128 * 1024 * 1024 or stamps.get(path) == stamp:
                continue
            source = path.read_text('utf-8-sig')
            if (path.stat().st_mtime_ns, path.stat().st_size) != stamp:
                continue
            for log in extract_logs(source):
                digest = hashlib.sha256(log.encode('utf-8')).hexdigest()
                target = output / (digest + '.ndjson')
                if not target.exists():
                    output.mkdir(parents=True, exist_ok=True)
                    target.write_text(log, encoding='utf-8', newline='\n')
                    print(f'{datetime.now(timezone.utc).isoformat()} collected {target.name}', flush=True)
                    copied += 1
            stamps[path] = stamp
        except (OSError, UnicodeError):
            continue
    return copied


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--wow-root', type=Path, default=Path('C:/Program Files (x86)/World of Warcraft/_retail_'))
    parser.add_argument('--file', type=Path, help='Read a specific exported SavedVariables file instead')
    parser.add_argument('--output', type=Path, default=ROOT / '.test-output/blender-client-logs')
    parser.add_argument('--watch', action='store_true')
    parser.add_argument('--duration', type=float, default=21600, help='Maximum watcher lifetime in seconds (default 6 hours)')
    args = parser.parse_args()
    if not 1 <= args.duration <= 86400:
        parser.error('duration must be 1..86400 seconds')
    started = time.monotonic(); stamps = {}; total = 0
    print(f'Collecting Blender logs to {args.output.resolve()}', flush=True)
    while True:
        paths = [args.file] if args.file else list((args.wow_root / 'WTF/Account').glob('**/SavedVariables/totalRP3*.lua'))
        total += collect(paths, args.output, stamps)
        if not args.watch or time.monotonic() - started >= args.duration:
            break
        time.sleep(3)
    print(f'Finished: {total} new log(s)', flush=True)


if __name__ == '__main__':
    main()
