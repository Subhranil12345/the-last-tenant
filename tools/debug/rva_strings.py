"""Which function of an unsymbolised x64 PE holds an RVA, and which strings it refers to.

usage: rva_strings.py <exe> <rva hex> [<rva hex> ...]

Uses the image's own exception table (.pdata) for the function's bounds and
lists the text it loads by RIP-relative LEA (Godot's error macros carry the
function and file names, so this often names the function). Read-only.
"""
import bisect
import struct
import sys


class Image:
    def __init__(self, path):
        self.f = open(path, "rb")
        head = self.f.read(0x1000)
        lfanew = struct.unpack_from("<I", head, 0x3C)[0]
        nsec = struct.unpack_from("<H", head, lfanew + 6)[0]
        opt_size = struct.unpack_from("<H", head, lfanew + 20)[0]
        opt = lfanew + 24
        self.image_base = struct.unpack_from("<Q", head, opt + 24)[0]
        # data directory 3 = exception table
        self.pdata_rva, self.pdata_size = struct.unpack_from("<II", head, opt + 112 + 3 * 8)
        self.sections = []
        table = opt + opt_size
        if table + nsec * 40 > len(head):
            self.f.seek(0)
            head = self.f.read(table + nsec * 40)
        for i in range(nsec):
            off = table + i * 40
            name = head[off:off + 8].rstrip(b"\x00").decode("ascii", "replace")
            vsize, vaddr, rsize, rptr = struct.unpack_from("<IIII", head, off + 8)
            self.sections.append((name, vaddr, max(vsize, rsize), rptr, rsize))
        raw = self.read(self.pdata_rva, self.pdata_size)
        count = len(raw) // 12
        self.funcs = [struct.unpack_from("<III", raw, i * 12) for i in range(count)]
        self.funcs = [f for f in self.funcs if f[0]]
        self.funcs.sort()
        self.starts = [f[0] for f in self.funcs]

    def section(self, rva):
        for name, vaddr, size, rptr, rsize in self.sections:
            if vaddr <= rva < vaddr + size:
                return name, vaddr, rptr, rsize
        return None

    def read(self, rva, size):
        sec = self.section(rva)
        if sec is None:
            return b""
        _name, vaddr, rptr, rsize = sec
        offset = rva - vaddr
        if offset >= rsize:
            return b""
        self.f.seek(rptr + offset)
        return self.f.read(min(size, rsize - offset))

    def function(self, rva):
        i = bisect.bisect_right(self.starts, rva) - 1
        if i >= 0 and self.funcs[i][0] <= rva < self.funcs[i][1]:
            return self.funcs[i][0], self.funcs[i][1]
        return None

    def text_at(self, rva):
        raw = self.read(rva, 200)
        end = raw.find(b"\x00")
        if end < 4:
            return None
        chunk = raw[:end]
        if all(32 <= c < 127 for c in chunk):
            return chunk.decode("ascii")
        return None

    def strings_in(self, begin, end):
        code = self.read(begin, end - begin)
        found = []
        for i in range(len(code) - 7):
            if code[i] in (0x48, 0x4C) and code[i + 1] == 0x8D and (code[i + 2] & 0xC7) == 0x05:
                disp = struct.unpack_from("<i", code, i + 3)[0]
                target = begin + i + 7 + disp
                sec = self.section(target)
                if sec and sec[0] not in (".text",):
                    text = self.text_at(target)
                    if text:
                        found.append((begin + i, text))
        return found


def main():
    image = Image(sys.argv[1])
    print("image base 0x%X, %d functions in .pdata" % (image.image_base, len(image.funcs)))
    for arg in sys.argv[2:]:
        rva = int(arg, 16)
        fn = image.function(rva)
        if fn is None:
            print("\nRVA 0x%X: not inside a function of the exception table" % rva)
            continue
        begin, end = fn
        print("\nRVA 0x%X: function 0x%X..0x%X (%d bytes), at +0x%X" % (rva, begin, end, end - begin, rva - begin))
        seen = []
        for at, text in image.strings_in(begin, end):
            mark = "<" if at < rva else ">"
            line = "    %s +0x%05X  %s" % (mark, at - begin, text[:150])
            if text not in seen:
                seen.append(text)
                print(line)
        if not seen:
            print("    (no text references)")


if __name__ == "__main__":
    main()
