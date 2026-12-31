#!/usr/bin/env python3
"""peak-memory.py <command> …

Run a command on Windows and say the most memory that it and all it started had committed at one time (`peak: N MB`),
with its time. The sum is Windows' own, of a job object the command is put in. The exit code is the command's.
"""

import ctypes
import subprocess
import sys
import time
from ctypes import wintypes


class Limits(ctypes.Structure):
    """JOBOBJECT_EXTENDED_LIMIT_INFORMATION; only the last field is read."""

    _fields_ = [
        ("times", ctypes.c_int64 * 2),
        ("flags", wintypes.DWORD),
        ("working_set", ctypes.c_size_t * 2),
        ("active", wintypes.DWORD),
        ("affinity", ctypes.c_size_t),
        ("classes", wintypes.DWORD * 2),
        ("io", ctypes.c_uint64 * 6),
        ("limits", ctypes.c_size_t * 2),
        ("peak_process", ctypes.c_size_t),
        ("peak_job", ctypes.c_size_t),
    ]


EXTENDED_LIMITS = 9


def main():
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateJobObjectW.restype = wintypes.HANDLE
    kernel.CreateJobObjectW.argtypes = [ctypes.c_void_p, wintypes.LPCWSTR]
    kernel.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
    kernel.QueryInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD, ctypes.c_void_p]
    job = kernel.CreateJobObjectW(None, None)
    start = time.monotonic()
    process = subprocess.Popen(sys.argv[1:])
    # It starts its first child long after this line.
    if not job or not kernel.AssignProcessToJobObject(job, int(process._handle)):
        process.kill()
        raise ctypes.WinError(ctypes.get_last_error())
    code = process.wait()
    seconds = time.monotonic() - start
    said = Limits()
    if not kernel.QueryInformationJobObject(job, EXTENDED_LIMITS, ctypes.byref(said), ctypes.sizeof(said), None):
        raise ctypes.WinError(ctypes.get_last_error())
    print(f"peak: {said.peak_job // 1_000_000} MB, {seconds:.0f} s, the largest process {said.peak_process // 1_000_000} MB", flush=True)
    return code


sys.exit(main())
