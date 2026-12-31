"""Read-only audit of current Windows RPP JS_SER records. No REAPER required."""
import base64
from pathlib import Path
import re
import struct
import sys

FX = re.compile(rb'(?m)^( +)<JS "[^"\r\n]*/N2N (Arp|Step|Drum Arranger)\.jsfx"')
PLANE = 128 * 128 * 4
ZERO = bytes(PLANE)


def check(condition, message):
    if not condition:
        raise ValueError(message)


def scalar(data, offset):
    value = struct.unpack_from("<f", data, offset)[0]
    check(value.is_integer(), "expected integer")
    return int(value)


def sparse_arp(data):
    check(scalar(data, 4) == 1, "unsupported sparse Arp version")
    spans = scalar(data, 8)
    check(0 <= spans <= 4096, "invalid Arp form size")
    masks = [scalar(data, 12 + tab * 4) for tab in range(128)]
    check(all(0 <= mask <= 7 for mask in masks), "invalid Arp mask")
    offset = (3 + 128 + 32 + 8 * 128 + 5 * 128) * 4
    tail = offset + sum(mask.bit_count() for mask in masks) * PLANE
    check(tail + (2 + 128 + 3 * spans) * 4 == len(data), "invalid sparse Arp size")
    for tab, mask in enumerate(masks):
        if mask:
            planes = []
            for bit in (1, 2, 4):
                if mask & bit:
                    planes.append(data[offset:offset+PLANE])
                    offset += PLANE
                else:
                    planes.append(ZERO)
            yield tab, tuple(planes)


def tab_data(data, arp):
    if arp and scalar(data, 0) == -24633:
        yield from sparse_arp(data)
        return
    if arp:
        # Older dense formats predate the mute/form extension. Recognize their
        # exact lengths before interpreting the row and override array counts.
        bank_bytes = 3 * 128 * PLANE
        headers = {11: 0, 12: 4, 13: 8}
        sizes = {bank_bytes + (32 + n*128)*4 + masks: n for n, masks in headers.items()}
        arrays = sizes.get(len(data), 13)
        offset = (32 + arrays*128) * 4
        tail = offset + bank_bytes + headers[arrays]
        if len(data) != tail:
            check(len(data) >= tail + 130*4 and scalar(data, tail) == 24632,
                  "unsupported Arp trailer")
        for tab in range(128):
            start = offset + tab * PLANE
            planes = tuple(data[i:i+PLANE] for i in
                           (start, start+128*PLANE, start+256*PLANE))
            if any(p != ZERO for p in planes):
                yield tab, planes
        if len(data) == tail:
            return
        count_at = tail + 4 * 129
    else:
        check(scalar(data, 0) == 27060, "unsupported sparse version")
        offset = (1 + 32 + 10 * 128) * 4
        for _ in range(128):
            size = struct.unpack_from("<I", data, offset)[0]
            offset += 4 + ((size + 3) // 4) * 4
        seen = set()
        while (tab := scalar(data, offset)) != -1:
            check(0 <= tab < 80 and tab not in seen, "invalid or duplicate tab")
            seen.add(tab)
            offset += 7 * 4  # index, five overrides and mute
            yield tab, tuple(data[offset+i*PLANE:offset+(i+1)*PLANE] for i in range(3))
            offset += 3 * PLANE
        check(scalar(data, offset+12) == 24631, "missing form trailer")
        count_at = offset + 16
    spans = scalar(data, count_at)
    check(0 <= spans <= 4096 and count_at + 4 + 12*spans == len(data), "invalid form size")


def audit(path):
    raw = path.read_bytes()
    check(raw.count(b"<REAPER_PROJECT ") == 1, "expected a single RPP")
    records = []
    arp_bytes = 0
    for match in FX.finditer(raw):
        name = match[2].decode()
        close = b"\n" + match[1] + b">"
        end = raw.index(close, match.end()) + len(close)
        start = end + len(raw[end:end+64]) - len(raw[end:end+64].lstrip())
        if raw.startswith(b"JS_DIMS ", start):
            start = raw.index(b"\n", start) + 1 + len(match[1])
        check(raw.startswith(b"<JS_SER", start), "missing JS_SER")
        finish = raw.index(close, start)
        data = base64.b64decode(b"".join(raw[start+7:finish].split()), validate=True)
        tabs = dict(tab_data(data, name == "Arp"))
        if name == "Arp":
            arp_bytes += finish - start
        print(name, len(data), "decoded bytes, tabs", sorted(tabs))
        records.append((name, tabs))
    check(records, "no matching sequencers")
    print("Arp encoded bytes", arp_bytes, "of", len(raw))
    return records


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3):
        raise SystemExit("Usage: python tests/component_state.py song.rpp [comparison.rpp]")
    original = audit(Path(sys.argv[1]))
    if len(sys.argv) == 3:
        other = audit(Path(sys.argv[2]))
        check(original == other, "pattern planes differ in file order")
        print("PASS: same stored tabs and velocity, grid and length bytes in file order")
