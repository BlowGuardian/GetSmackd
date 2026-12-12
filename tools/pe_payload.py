#!/usr/bin/env python3
"""Read or replace one RCDATA resource inside a PE image.

The #GetSmackd loader carries the all-in-one launcher as RCDATA resource 103
and writes it to %LOCALAPPDATA%\\GetSmackd\\payload at every start. That makes
the embedded copy the overlay a user actually runs, so a release must put the
new launcher into the loader image. This tool does that without rebuilding the
loader:

    python pe_payload.py list  GetSmackd.exe
    python pe_payload.py get   GetSmackd.exe 103 out.bin
    python pe_payload.py put   GetSmackd.exe 103 RobRunAIO.exe

`put` appends the new bytes in a fresh section and repoints the resource data
entry at them, which keeps the rest of the image byte-identical.
"""
import struct
import sys


def align(n, a):
    return (n + a - 1) // a * a


class PE:
    def __init__(self, data):
        self.d = data
        if data[:2] != b"MZ":
            raise SystemExit("not a PE: no MZ")
        e_lfanew = struct.unpack_from("<I", data, 0x3C)[0]
        if data[e_lfanew:e_lfanew + 4] != b"PE\0\0":
            raise SystemExit("not a PE: no PE signature")
        self.nt = e_lfanew
        self.nsec = struct.unpack_from("<H", data, e_lfanew + 6)[0]
        opt = e_lfanew + 24
        self.opt = opt
        magic = struct.unpack_from("<H", data, opt)[0]
        if magic != 0x20B:
            raise SystemExit("not PE32+ (0x%X)" % magic)
        self.sec_align = struct.unpack_from("<I", data, opt + 32)[0]
        self.file_align = struct.unpack_from("<I", data, opt + 36)[0]
        self.size_image_off = opt + 56
        self.size_headers = struct.unpack_from("<I", data, opt + 60)[0]
        self.size_image = struct.unpack_from("<I", data, opt + 56)[0]
        self.dir_off = opt + 112  # data directories; [2] = resources
        self.sec_tab = opt + 240
        self.sections = []
        for i in range(self.nsec):
            o = self.sec_tab + i * 40
            name = data[o:o + 8].rstrip(b"\0").decode("latin1")
            vsize, va, rsize, roff = struct.unpack_from("<IIII", data, o + 8)
            chars = struct.unpack_from("<I", data, o + 36)[0]
            self.sections.append(dict(name=name, vsize=vsize, va=va, rsize=rsize,
                                      roff=roff, chars=chars, hdr=o))

    def rva_to_off(self, rva):
        for s in self.sections:
            span = max(s["vsize"], s["rsize"])
            if s["va"] <= rva < s["va"] + span:
                return s["roff"] + (rva - s["va"])
        raise SystemExit("rva 0x%X is outside every section" % rva)

    def res_dir(self):
        rva = struct.unpack_from("<I", self.d, self.dir_off + 2 * 8)[0]
        if not rva:
            raise SystemExit("image has no resource directory")
        return rva

    def _entries(self, off):
        named, ids = struct.unpack_from("<HH", self.d, off + 12)
        out = []
        for i in range(named + ids):
            e = off + 16 + i * 8
            name, target = struct.unpack_from("<II", self.d, e)
            out.append((name, target))
        return out

    def find_data_entry(self, type_id, name_id):
        base = self.res_dir()
        for tname, toff in self._entries(self.rva_to_off(base)):
            if not (toff & 0x80000000):
                continue
            if tname != type_id:
                continue
            names_off = self.rva_to_off(base + (toff & 0x7FFFFFFF))
            for nname, noff in self._entries(names_off):
                if not (noff & 0x80000000):
                    continue
                if nname != name_id:
                    continue
                langs_off = self.rva_to_off(base + (noff & 0x7FFFFFFF))
                for _lname, loff in self._entries(langs_off):
                    if loff & 0x80000000:
                        continue
                    return self.rva_to_off(base + loff)
        raise SystemExit("resource %d/%d not found" % (type_id, name_id))

    def list(self):
        base = self.res_dir()
        for tname, toff in self._entries(self.rva_to_off(base)):
            if not (toff & 0x80000000):
                continue
            names_off = self.rva_to_off(base + (toff & 0x7FFFFFFF))
            for nname, noff in self._entries(names_off):
                if not (noff & 0x80000000):
                    continue
                langs_off = self.rva_to_off(base + (noff & 0x7FFFFFFF))
                for _l, loff in self._entries(langs_off):
                    if loff & 0x80000000:
                        continue
                    de = self.rva_to_off(base + loff)
                    rva, size = struct.unpack_from("<II", self.d, de)
                    print("type %-6d name %-6d size %-10d rva 0x%X" %
                          (tname, nname, size, rva))

    def get(self, type_id, name_id):
        de = self.find_data_entry(type_id, name_id)
        rva, size = struct.unpack_from("<II", self.d, de)
        off = self.rva_to_off(rva)
        return self.d[off:off + size]

    def put_in_place(self, type_id, name_id, payload):
        """Rewrite the payload section this tool added on an earlier run.

        The section is the last one, so growing it only moves the end of the
        file. Reusing it keeps a release from adding another copy of the
        launcher to the image every time.
        """
        secs = [s for s in self.sections if s["name"] == ".rsrc2"]
        if not secs:
            return None
        sec = secs[0]                       # the first copy this tool added
        first = self.sections.index(sec)
        # Every section after it must be another copy, or dropping them to the
        # end of the file would cut real data.
        if any(s["name"] != ".rsrc2" for s in self.sections[first:]):
            return None
        de = self.find_data_entry(type_id, name_id)
        raw = align(len(payload), self.file_align)
        out = bytearray(self.d[:sec["roff"]])
        out += payload
        out += b"\0" * (raw - len(payload))
        h = sec["hdr"]
        struct.pack_into("<I", out, h + 8, len(payload))          # VirtualSize
        struct.pack_into("<I", out, h + 16, raw)                  # SizeOfRawData
        struct.pack_into("<H", out, self.nt + 6, first + 1)       # drop later copies
        struct.pack_into("<I", out, self.size_image_off,
                         sec["va"] + align(len(payload), self.sec_align))
        struct.pack_into("<II", out, de, sec["va"], len(payload))
        return bytes(out)

    def put(self, type_id, name_id, payload):
        reused = self.put_in_place(type_id, name_id, payload)
        if reused is not None:
            return reused
        de = self.find_data_entry(type_id, name_id)
        new_va = align(max(s["va"] + max(s["vsize"], s["rsize"])
                           for s in self.sections), self.sec_align)
        new_off = align(len(self.d), self.file_align)
        hdr_end = self.sec_tab + self.nsec * 40
        if hdr_end + 40 > self.size_headers:
            raise SystemExit("no room for another section header")
        raw = align(len(payload), self.file_align)

        out = bytearray(self.d)
        out += b"\0" * (new_off - len(out))
        out += payload
        out += b"\0" * (raw - len(payload))

        h = hdr_end
        struct.pack_into("<8sIIIIIIHHI", out, h, b".rsrc2", len(payload), new_va,
                         raw, new_off, 0, 0, 0, 0, 0x40000040)
        struct.pack_into("<H", out, self.nt + 6, self.nsec + 1)
        struct.pack_into("<I", out, self.size_image_off,
                         new_va + align(len(payload), self.sec_align))

        struct.pack_into("<II", out, de, new_va, len(payload))
        return bytes(out)


def main(argv):
    if len(argv) < 3:
        raise SystemExit(__doc__)
    verb, exe = argv[1], argv[2]
    data = open(exe, "rb").read()
    pe = PE(data)
    if verb == "list":
        pe.list()
    elif verb == "get":
        rid = int(argv[3])
        blob = pe.get(10, rid)
        open(argv[4], "wb").write(blob)
        print("wrote %d bytes" % len(blob))
    elif verb == "put":
        rid = int(argv[3])
        blob = open(argv[4], "rb").read()
        out = pe.put(10, rid, blob)
        open(exe, "wb").write(out)
        print("replaced resource %d with %d bytes; image %d -> %d" %
              (rid, len(blob), len(data), len(out)))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
