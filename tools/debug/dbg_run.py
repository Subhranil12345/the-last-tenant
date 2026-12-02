"""Run a program under a minimal debugger and record how it dies.

For a crash or a hang that leaves nothing in the log: Godot's crash handler
only reports the main thread, so a fault on the audio or a worker thread just
ends the process with 0xC0000005 (the test runner then says "exited with code
3221225477 but reported no failures").

usage: python tools/debug/dbg_run.py <outdir> <tag> [--debug-heap] [--deadline SECONDS] [--cwd DIR] -- <exe> <args...>

  <outdir>/<tag>.out   the program's stdout and stderr
  <outdir>/<tag>.dbg   threads, exceptions with registers and stacks, the exit code
  one summary line on stdout

Give it Godot's main exe (not the _console wrapper), e.g. a test scene:

  python tools/debug/dbg_run.py out run1 --cwd . -- <Godot_..._win64.exe> --headless --path . res://tests/unit_test.tscn

--debug-heap   run with the Windows debug heap, which fills freed memory. A
               use-after-free that is silent most of the time then shows on
               every run (as a fault, or as a hang that the deadline catches
               with the stack of every thread). Slower.
--deadline     seconds before a still-running process is dumped and ended
               (default 600).

Stack frames are module+offset. For frames inside Godot's exe,
tools/debug/rva_strings.py names the function where it can.
Windows x64 only; nothing is installed or changed.
"""
import ctypes as C
import ctypes.wintypes as W
import msvcrt
import os
import struct
import subprocess
import sys
import time

k32 = C.WinDLL("kernel32", use_last_error=True)
dbghelp = C.WinDLL("dbghelp", use_last_error=True)

DEBUG_ONLY_THIS_PROCESS = 0x2
CREATE_NO_WINDOW = 0x08000000
STARTF_USESTDHANDLES = 0x100
DBG_CONTINUE = 0x00010002
DBG_EXCEPTION_NOT_HANDLED = 0x80010001
EXC_BREAKPOINT = 0x80000003
EXC_SINGLE_STEP = 0x80000004
EXC_THREAD_NAME = 0x406D1388
EXC_ACCESS_VIOLATION = 0xC0000005
EXC_NAMES = {
    0xC0000005: "ACCESS_VIOLATION", 0xC0000374: "HEAP_CORRUPTION", 0xC0000409: "STACK_BUFFER_OVERRUN/FAILFAST",
    0xC00000FD: "STACK_OVERFLOW", 0xC000001D: "ILLEGAL_INSTRUCTION", 0xC0000094: "INT_DIVIDE_BY_ZERO",
    0xE06D7363: "C++ exception", 0x80000003: "BREAKPOINT", 0xC0000008: "INVALID_HANDLE", 0xC0000420: "ASSERTION",
    0x40010006: "DBG_PRINTEXCEPTION_C", 0x4001000A: "DBG_PRINTEXCEPTION_WIDE_C", 0x406D1388: "thread name",
}
CONTEXT_SIZE = 1232
CONTEXT_FULL = 0x10000B
REGS = [("rax", 0x78), ("rcx", 0x80), ("rdx", 0x88), ("rbx", 0x90), ("rsp", 0x98), ("rbp", 0xA0), ("rsi", 0xA8),
        ("rdi", 0xB0), ("r8", 0xB8), ("r9", 0xC0), ("r10", 0xC8), ("r11", 0xD0), ("r12", 0xD8), ("r13", 0xE0),
        ("r14", 0xE8), ("r15", 0xF0), ("rip", 0xF8)]


class STARTUPINFOW(C.Structure):
    _fields_ = [("cb", W.DWORD), ("lpReserved", W.LPWSTR), ("lpDesktop", W.LPWSTR), ("lpTitle", W.LPWSTR),
                ("dwX", W.DWORD), ("dwY", W.DWORD), ("dwXSize", W.DWORD), ("dwYSize", W.DWORD),
                ("dwXCountChars", W.DWORD), ("dwYCountChars", W.DWORD), ("dwFillAttribute", W.DWORD),
                ("dwFlags", W.DWORD), ("wShowWindow", W.WORD), ("cbReserved2", W.WORD), ("lpReserved2", C.c_void_p),
                ("hStdInput", W.HANDLE), ("hStdOutput", W.HANDLE), ("hStdError", W.HANDLE)]


class PROCESS_INFORMATION(C.Structure):
    _fields_ = [("hProcess", W.HANDLE), ("hThread", W.HANDLE), ("dwProcessId", W.DWORD), ("dwThreadId", W.DWORD)]


class MEMORY_BASIC_INFORMATION(C.Structure):
    _fields_ = [("BaseAddress", C.c_uint64), ("AllocationBase", C.c_uint64), ("AllocationProtect", W.DWORD),
                ("PartitionId", W.WORD), ("_pad", W.WORD), ("RegionSize", C.c_uint64), ("State", W.DWORD),
                ("Protect", W.DWORD), ("Type", W.DWORD), ("_pad2", W.DWORD)]


k32.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, C.c_void_p, C.c_void_p, W.BOOL, W.DWORD, C.c_void_p, W.LPCWSTR,
                               C.c_void_p, C.c_void_p]
k32.CreateProcessW.restype = W.BOOL
k32.WaitForDebugEvent.argtypes = [C.c_void_p, W.DWORD]
k32.WaitForDebugEvent.restype = W.BOOL
k32.ContinueDebugEvent.argtypes = [W.DWORD, W.DWORD, W.DWORD]
k32.ContinueDebugEvent.restype = W.BOOL
k32.ReadProcessMemory.argtypes = [W.HANDLE, C.c_uint64, C.c_void_p, C.c_size_t, C.POINTER(C.c_size_t)]
k32.ReadProcessMemory.restype = W.BOOL
k32.GetThreadContext.argtypes = [W.HANDLE, C.c_void_p]
k32.GetThreadContext.restype = W.BOOL
k32.VirtualQueryEx.argtypes = [W.HANDLE, C.c_uint64, C.c_void_p, C.c_size_t]
k32.VirtualQueryEx.restype = C.c_size_t
k32.GetFinalPathNameByHandleW.argtypes = [W.HANDLE, W.LPWSTR, W.DWORD, W.DWORD]
k32.GetFinalPathNameByHandleW.restype = W.DWORD
k32.CloseHandle.argtypes = [W.HANDLE]
k32.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
k32.VirtualAlloc.argtypes = [C.c_void_p, C.c_size_t, W.DWORD, W.DWORD]
k32.VirtualAlloc.restype = C.c_void_p
k32.LocalFree.argtypes = [C.c_void_p]
k32.GetThreadTimes.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_void_p, C.c_void_p]
k32.GetThreadTimes.restype = W.BOOL
try:
    k32.GetThreadDescription.argtypes = [W.HANDLE, C.POINTER(C.c_void_p)]
    k32.GetThreadDescription.restype = C.c_long
    HAVE_DESC = True
except AttributeError:
    HAVE_DESC = False

dbghelp.SymInitializeW.argtypes = [W.HANDLE, W.LPCWSTR, W.BOOL]
dbghelp.SymInitializeW.restype = W.BOOL
dbghelp.SymRefreshModuleList.argtypes = [W.HANDLE]
dbghelp.SymRefreshModuleList.restype = W.BOOL
dbghelp.SymSetOptions.argtypes = [W.DWORD]
dbghelp.SymSetOptions.restype = W.DWORD
dbghelp.StackWalk64.argtypes = [W.DWORD, W.HANDLE, W.HANDLE, C.c_void_p, C.c_void_p, C.c_void_p, C.c_void_p,
                                C.c_void_p, C.c_void_p]
dbghelp.StackWalk64.restype = W.BOOL
dbghelp.SymFromAddrW.argtypes = [W.HANDLE, C.c_uint64, C.POINTER(C.c_uint64), C.c_void_p]
dbghelp.SymFromAddrW.restype = W.BOOL
dbghelp.SymCleanup.argtypes = [W.HANDLE]
FN_TABLE = C.cast(dbghelp.SymFunctionTableAccess64, C.c_void_p)
FN_MODBASE = C.cast(dbghelp.SymGetModuleBase64, C.c_void_p)


class Debugger:
    def __init__(self, log):
        self.log = log
        self.t0 = time.perf_counter()
        self.hproc = None
        self.pid = 0
        self.main_tid = 0
        self.threads = {}      # tid -> dict(handle, start, born, died, name)
        self.modules = []      # (base, size, name)
        self.sym = False
        self.ctx = k32.VirtualAlloc(None, 4096, 0x3000, 0x04)   # page aligned, for CONTEXT
        self.exceptions = []   # (time, tid, code, first_chance, where)
        self.exit_code = None
        self.dumped = 0

    def now(self):
        return time.perf_counter() - self.t0

    def say(self, text=""):
        self.log.write(text + "\n")
        self.log.flush()

    def read(self, addr, size):
        buf = C.create_string_buffer(size)
        got = C.c_size_t(0)
        if not k32.ReadProcessMemory(self.hproc, addr, buf, size, C.byref(got)):
            return None
        return buf.raw[:got.value]

    def add_module(self, base, hfile, fallback):
        name = fallback
        if hfile:
            buf = C.create_unicode_buffer(1024)
            if k32.GetFinalPathNameByHandleW(hfile, buf, 1024, 0):
                name = os.path.basename(buf.value)
            k32.CloseHandle(hfile)
        size = 0
        head = self.read(base, 0x1000)
        if head and head[:2] == b"MZ":
            lfanew = struct.unpack_from("<I", head, 0x3C)[0]
            if lfanew + 84 <= len(head):
                size = struct.unpack_from("<I", head, lfanew + 80)[0]
        self.modules.append((base, size, name))
        return name, size

    def where(self, addr):
        for base, size, name in self.modules:
            if base <= addr < base + max(size, 1):
                text = "%s+0x%X" % (name, addr - base)
                sym = self.symbol(addr)
                return text + (" (%s)" % sym if sym else "")
        return "0x%X" % addr

    def symbol(self, addr):
        if not self.sym:
            return ""
        buf = C.create_string_buffer(88 + 2 * 600)
        struct.pack_into("<I", buf, 0, 88)
        struct.pack_into("<I", buf, 80, 512)
        disp = C.c_uint64(0)
        if not dbghelp.SymFromAddrW(self.hproc, addr, C.byref(disp), buf):
            return ""
        name_len = struct.unpack_from("<I", buf, 76)[0]
        name = buf.raw[84:84 + 2 * name_len].decode("utf-16-le", "replace")
        return "%s+0x%X" % (name, disp.value)

    def ensure_symbols(self):
        if not self.sym:
            dbghelp.SymSetOptions(0x00000002 | 0x00000004 | 0x00000200 | 0x00080000)
            self.sym = bool(dbghelp.SymInitializeW(self.hproc, os.path.dirname(os.path.abspath(__file__)), True))
        else:
            dbghelp.SymRefreshModuleList(self.hproc)

    def context(self, hthread):
        C.memset(self.ctx, 0, CONTEXT_SIZE)
        C.cast(self.ctx + 0x30, C.POINTER(W.DWORD))[0] = CONTEXT_FULL
        if not k32.GetThreadContext(hthread, self.ctx):
            return None
        raw = C.string_at(self.ctx, CONTEXT_SIZE)
        return {name: struct.unpack_from("<Q", raw, off)[0] for name, off in REGS}

    def stack(self, hthread, limit):
        regs = self.context(hthread)
        if regs is None:
            return None, []
        frame = C.create_string_buffer(512)
        struct.pack_into("<Q", frame, 0, regs["rip"])
        struct.pack_into("<I", frame, 12, 3)
        struct.pack_into("<Q", frame, 32, regs["rbp"])
        struct.pack_into("<I", frame, 44, 3)
        struct.pack_into("<Q", frame, 48, regs["rsp"])
        struct.pack_into("<I", frame, 60, 3)
        out = []
        for _ in range(limit):
            if not dbghelp.StackWalk64(0x8664, self.hproc, hthread, frame, self.ctx, None, FN_TABLE, FN_MODBASE, None):
                break
            pc = struct.unpack_from("<Q", frame, 0)[0]
            if pc == 0:
                break
            out.append(pc)
        return regs, out

    def describe(self, tid):
        info = self.threads.get(tid)
        if info is None:
            return "thread %d (unknown)" % tid
        name = info.get("name") or ""
        if HAVE_DESC and info["handle"]:
            ptr = C.c_void_p()
            if k32.GetThreadDescription(info["handle"], C.byref(ptr)) >= 0 and ptr.value:
                text = C.wstring_at(ptr.value)
                k32.LocalFree(ptr)
                if text:
                    name = text
        cpu = ""
        if info["handle"]:
            times = (C.c_uint64 * 4)()
            if k32.GetThreadTimes(info["handle"], C.byref(times, 0), C.byref(times, 8), C.byref(times, 16),
                                  C.byref(times, 24)):
                cpu = ", cpu %.2fs" % ((times[2] + times[3]) / 1e7)
        return "thread %d%s%s, born %.2fs, start %s%s" % (
            tid, " MAIN" if tid == self.main_tid else "", " '%s'" % name if name else "", info["born"],
            self.where(info["start"]), cpu)

    def dump_all(self, title, faulting_tid=None, deep=60, shallow=28):
        self.dumped += 1
        self.ensure_symbols()
        self.say("---- %s (t=%.3fs, %d live threads) ----" % (
            title, self.now(), sum(1 for t in self.threads.values() if t["died"] is None)))
        order = sorted(self.threads, key=lambda t: (t != faulting_tid, t != self.main_tid, t))
        for tid in order:
            info = self.threads[tid]
            if info["died"] is not None:
                continue
            regs, frames = self.stack(info["handle"], deep if tid in (faulting_tid, self.main_tid) else shallow)
            self.say(("FAULTING " if tid == faulting_tid else "") + self.describe(tid))
            if regs is None:
                self.say("    (no context)")
                continue
            if tid == faulting_tid:
                self.say("    " + " ".join("%s=%016X" % (n, regs[n]) for n, _ in REGS[:6]))
                self.say("    " + " ".join("%s=%016X" % (n, regs[n]) for n, _ in REGS[6:12]))
                self.say("    " + " ".join("%s=%016X" % (n, regs[n]) for n, _ in REGS[12:]))
                code = self.read(regs["rip"] - 32, 80)
                if code:
                    self.say("    code rip-32: " + code[:32].hex())
                    self.say("    code rip   : " + code[32:].hex())
                raw = self.read(regs["rsp"], 8 * 96)
                if raw:
                    hits = []
                    for i in range(len(raw) // 8):
                        value = struct.unpack_from("<Q", raw, i * 8)[0]
                        if any(b <= value < b + s for b, s, _ in self.modules):
                            hits.append("rsp+0x%X: %s" % (i * 8, self.where(value)))
                    self.say("    stack words pointing into modules:")
                    for hit in hits:
                        self.say("        " + hit)
            for i, pc in enumerate(frames):
                self.say("    #%02d %s" % (i, self.where(pc)))
        self.say("---- end ----")

    def region(self, addr):
        mbi = MEMORY_BASIC_INFORMATION()
        if not k32.VirtualQueryEx(self.hproc, addr, C.byref(mbi), C.sizeof(mbi)):
            return "not queryable (outside user space?)"
        state = {0x1000: "COMMIT", 0x2000: "RESERVE", 0x10000: "FREE"}.get(mbi.State, hex(mbi.State))
        kind = {0x20000: "PRIVATE", 0x40000: "MAPPED", 0x1000000: "IMAGE"}.get(mbi.Type, hex(mbi.Type))
        return "region base 0x%X size 0x%X state %s protect 0x%X type %s alloc base 0x%X" % (
            mbi.BaseAddress, mbi.RegionSize, state, mbi.Protect, kind, mbi.AllocationBase)

    def run(self, command, workdir, out_path, deadline):
        out = open(out_path, "wb")
        nul = open(os.devnull, "rb")
        h_out = msvcrt.get_osfhandle(out.fileno())
        h_in = msvcrt.get_osfhandle(nul.fileno())
        os.set_handle_inheritable(h_out, True)
        os.set_handle_inheritable(h_in, True)
        si = STARTUPINFOW()
        si.cb = C.sizeof(si)
        si.dwFlags = STARTF_USESTDHANDLES
        si.hStdInput, si.hStdOutput, si.hStdError = h_in, h_out, h_out
        pi = PROCESS_INFORMATION()
        cmd = C.create_unicode_buffer(subprocess.list2cmdline(command))
        if not k32.CreateProcessW(None, cmd, None, None, True, DEBUG_ONLY_THIS_PROCESS | CREATE_NO_WINDOW, None,
                                  workdir, C.byref(si), C.byref(pi)):
            raise C.WinError(C.get_last_error())
        self.pid = pi.dwProcessId
        self.say("command: %s" % subprocess.list2cmdline(command))
        self.say("pid %d, _NO_DEBUG_HEAP=%s" % (self.pid, os.environ.get("_NO_DEBUG_HEAP", "(unset: debug heap on)")))
        event = C.create_string_buffer(256)
        seen_first_breakpoint = False
        killed = False
        while True:
            if not k32.WaitForDebugEvent(event, 500):
                if self.now() > deadline and not killed:
                    self.say("DEADLINE of %ds passed: the process is still running" % deadline)
                    self.dump_all("all threads at the deadline")
                    k32.TerminateProcess(self.hproc, 0xDEAD)
                    killed = True
                continue
            code, pid, tid = struct.unpack_from("<III", event.raw, 0)
            status = DBG_CONTINUE
            raw = event.raw
            if code == 3:      # CREATE_PROCESS
                hfile, hproc, hthread, base = struct.unpack_from("<QQQQ", raw, 16)
                start = struct.unpack_from("<Q", raw, 16 + 48)[0]
                self.hproc = hproc
                self.main_tid = tid
                self.threads[tid] = {"handle": hthread, "start": start, "born": self.now(), "died": None, "name": ""}
                name, size = self.add_module(base, hfile, "exe")
                self.say("%8.3f process created: %s base 0x%X size 0x%X, main thread %d" % (
                    self.now(), name, base, size, tid))
            elif code == 2:    # CREATE_THREAD
                hthread, _tls, start = struct.unpack_from("<QQQ", raw, 16)
                self.threads[tid] = {"handle": hthread, "start": start, "born": self.now(), "died": None, "name": ""}
                self.say("%8.3f thread %d created, start %s" % (self.now(), tid, self.where(start)))
            elif code == 4:    # EXIT_THREAD
                exit_code = struct.unpack_from("<I", raw, 16)[0]
                if tid in self.threads:
                    self.threads[tid]["died"] = self.now()
                self.say("%8.3f thread %d exited, code 0x%X%s" % (
                    self.now(), tid, exit_code, " (MAIN)" if tid == self.main_tid else ""))
            elif code == 5:    # EXIT_PROCESS
                self.exit_code = struct.unpack_from("<I", raw, 16)[0]
                self.say("%8.3f PROCESS EXIT, code 0x%X (%d)" % (self.now(), self.exit_code, self.exit_code))
                k32.ContinueDebugEvent(pid, tid, DBG_CONTINUE)
                break
            elif code == 6:    # LOAD_DLL
                hfile, base = struct.unpack_from("<QQ", raw, 16)
                name, size = self.add_module(base, hfile, "dll@0x%X" % base)
                self.say("%8.3f dll %s base 0x%X size 0x%X" % (self.now(), name, base, size))
            elif code == 7:    # UNLOAD_DLL
                base = struct.unpack_from("<Q", raw, 16)[0]
                self.say("%8.3f dll unloaded: %s" % (self.now(), self.where(base)))
            elif code == 8:    # OUTPUT_DEBUG_STRING
                ptr, wide, length = struct.unpack_from("<QHH", raw, 16)
                data = self.read(ptr, length * (2 if wide else 1)) or b""
                text = data.decode("utf-16-le" if wide else "mbcs", "replace").rstrip("\x00\r\n")
                self.say("%8.3f debug string: %s" % (self.now(), text))
            elif code == 1:    # EXCEPTION
                exc, _flags, _rec, addr, nparams = struct.unpack_from("<IIQQI", raw, 16)
                params = struct.unpack_from("<15Q", raw, 16 + 32)[:min(nparams, 15)]
                first = struct.unpack_from("<I", raw, 16 + 152)[0]
                if exc == EXC_BREAKPOINT and not seen_first_breakpoint:
                    seen_first_breakpoint = True
                    self.say("%8.3f loader breakpoint" % self.now())
                elif exc == EXC_THREAD_NAME:
                    status = DBG_EXCEPTION_NOT_HANDLED
                    if nparams >= 3:
                        text = (self.read(params[1], 128) or b"").split(b"\x00")[0].decode("mbcs", "replace")
                        target = tid if (params[2] & 0xFFFFFFFF) == 0xFFFFFFFF else params[2] & 0xFFFFFFFF
                        if target in self.threads:
                            self.threads[target]["name"] = text
                        self.say("%8.3f thread %d named '%s'" % (self.now(), target, text))
                else:
                    status = DBG_EXCEPTION_NOT_HANDLED
                    name = EXC_NAMES.get(exc, "")
                    self.say("%8.3f EXCEPTION 0x%08X %s, %s chance, thread %d%s, at %s" % (
                        self.now(), exc, name, "first" if first else "SECOND", tid,
                        " (MAIN)" if tid == self.main_tid else "", self.where(addr)))
                    self.exceptions.append((self.now(), tid, exc, bool(first), self.where(addr)))
                    if exc == EXC_ACCESS_VIOLATION and nparams >= 2:
                        kind = {0: "read of", 1: "write to", 8: "execute at"}.get(params[0], "access %d to" % params[0])
                        self.say("         %s address 0x%X: %s" % (kind, params[1], self.region(params[1])))
                    elif params:
                        self.say("         parameters: " + " ".join("0x%X" % p for p in params))
                    serious = exc not in (0xE06D7363, 0x40010006, 0x4001000A, EXC_SINGLE_STEP)
                    if serious and first and self.dumped < 3:
                        self.dump_all("exception 0x%08X" % exc, faulting_tid=tid)
            k32.ContinueDebugEvent(pid, tid, status)
        out.close()
        nul.close()
        if self.sym:
            dbghelp.SymCleanup(self.hproc)


def main():
    args = sys.argv[1:]
    split = args.index("--")
    mine, command = args[:split], args[split + 1:]
    outdir, tag = mine[0], mine[1]
    deadline = int(mine[mine.index("--deadline") + 1]) if "--deadline" in mine else 600
    if "--debug-heap" in mine:
        os.environ.pop("_NO_DEBUG_HEAP", None)
    else:
        os.environ["_NO_DEBUG_HEAP"] = "1"
    os.makedirs(outdir, exist_ok=True)
    workdir = mine[mine.index("--cwd") + 1] if "--cwd" in mine else None
    with open(os.path.join(outdir, tag + ".dbg"), "w", encoding="utf-8", newline="\n") as log:
        dbg = Debugger(log)
        dbg.run(command, workdir, os.path.join(outdir, tag + ".out"), deadline)
        serious = [e for e in dbg.exceptions if e[2] not in (0xE06D7363, 0x40010006, 0x4001000A)]
        summary = "%s: exit 0x%X after %.1fs, %d exception event(s)" % (
            tag, dbg.exit_code if dbg.exit_code is not None else -1, dbg.now(), len(serious))
        for when, tid, exc, first, where in serious[:4]:
            summary += " | %.2fs 0x%08X %s thread %d%s at %s" % (
                when, exc, "1st" if first else "2nd", tid, " MAIN" if tid == dbg.main_tid else "", where)
        dbg.say(summary)
    print(summary)


if __name__ == "__main__":
    main()
