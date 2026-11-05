"""Win32 no-reparse media opens, including pinned directory ancestry."""

import os
from pathlib import Path
import re


REPARSE_POINT = 0x400
DIRECTORY = 0x10
_DEVICE = re.compile(r"(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?", re.I)


class WindowsFileAPI:
    def __init__(self):
        import ctypes
        from ctypes import wintypes
        import msvcrt

        class FileInformation(ctypes.Structure):
            _fields_ = [
                ("attributes", wintypes.DWORD), ("created", wintypes.FILETIME),
                ("accessed", wintypes.FILETIME), ("written", wintypes.FILETIME),
                ("volume", wintypes.DWORD), ("size_high", wintypes.DWORD),
                ("size_low", wintypes.DWORD), ("links", wintypes.DWORD),
                ("index_high", wintypes.DWORD), ("index_low", wintypes.DWORD),
            ]

        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD,
                                      wintypes.LPVOID, wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
        kernel.CreateFileW.restype = wintypes.HANDLE
        kernel.GetFileInformationByHandle.argtypes = [wintypes.HANDLE, ctypes.POINTER(FileInformation)]
        kernel.GetFileInformationByHandle.restype = wintypes.BOOL
        kernel.GetFileType.argtypes = [wintypes.HANDLE]
        kernel.GetFileType.restype = wintypes.DWORD
        kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        kernel.CloseHandle.restype = wintypes.BOOL
        self.kernel, self.ctypes, self.info_type, self.msvcrt = kernel, ctypes, FileInformation, msvcrt

    def open(self, path: Path) -> int:
        # OPEN_REPARSE_POINT rejects links after opening; deny WRITE/DELETE sharing
        # so verified parents cannot be replaced while opening their children.
        absolute = str(path)
        if not absolute.startswith("\\\\?\\"):
            absolute = "\\\\?\\UNC\\" + absolute[2:] if absolute.startswith("\\\\") else "\\\\?\\" + absolute
        handle = self.kernel.CreateFileW(absolute, 0x80000000, 1, None, 3,
                                         0x00200000 | 0x02000000, None)
        if handle == self.ctypes.c_void_p(-1).value:
            raise self.ctypes.WinError(self.ctypes.get_last_error())
        return handle

    def information(self, handle: int) -> tuple[int, int, bool]:
        info = self.info_type()
        if not self.kernel.GetFileInformationByHandle(handle, self.ctypes.byref(info)):
            raise self.ctypes.WinError(self.ctypes.get_last_error())
        return info.attributes, info.links, self.kernel.GetFileType(handle) == 1

    def to_fd(self, handle: int) -> int:
        return self.msvcrt.open_osfhandle(handle, os.O_RDONLY | os.O_BINARY)

    def close(self, handle: int) -> None:
        self.kernel.CloseHandle(handle)


def open_windows_media(root: Path, key: str, *, api=None) -> int:
    api = api if api is not None else WindowsFileAPI()
    parts = key.split("/")
    if any(_DEVICE.fullmatch(part) for part in parts):
        raise OSError("Unsafe media source")
    handles = []
    path = root.absolute()
    try:
        for index, part in enumerate([None, *parts]):
            if part is not None:
                if part not in os.listdir(path):
                    raise OSError("Noncanonical media source")
                path = path / part
            handle = api.open(path)
            handles.append(handle)
            attributes, links, disk = api.information(handle)
            is_directory = index < len(parts)
            if (not disk or attributes & REPARSE_POINT
                    or bool(attributes & DIRECTORY) != is_directory
                    or (not is_directory and links != 1)):
                raise OSError("Unsafe media source")
        descriptor = api.to_fd(handles[-1])
        handles.pop()  # open_osfhandle transfers ownership to the CRT descriptor.
        return descriptor
    finally:
        for handle in reversed(handles):
            api.close(handle)
