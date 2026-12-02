#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# MIT License
#
# Copyright (c) 2026 benjarogit
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

"""Launch the Windows NoVR game under Proton with the gameplay HUD fix."""

import argparse
import hashlib
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

# The pistol and both shotgun firing paths ask the player for a VR-hand
# position at +0xa88. In NoVR that can return the map origin. Use the same
# eye-position method (+0x5a0) that the diagnostic shot uses.
WEAPON_SERVER_HASH = "d42176738b96e66a6a233dd0dc4d35f421cbe7de37c30e0db25339165f38d082"
WEAPON_SHOT_ORIGINAL = bytes.fromhex("ff 90 88 0a 00 00")
WEAPON_SHOT_EYE = bytes.fromhex("ff 90 a0 05 00 00")
WEAPON_ORIGIN_PATCHES = tuple(
    (offset, WEAPON_SHOT_ORIGINAL, WEAPON_SHOT_EYE)
    for offset in (0xa27516, 0x854551, 0x854a17)
)
# Player weapon switching can continue past the empty-ammo check.
EMPTY_WEAPON_SWITCH_PATCH = (0x324d32, bytes.fromhex("75 66"), bytes.fromhex("eb 66"))
# Keep the client weapon selection visibility check and allow an empty entry.
EMPTY_WEAPON_SELECTION_PATCH = (0x533036, bytes.fromhex("74 08"), bytes.fromhex("90 90"))

HUD_CLIENT_HASH = "304140d1f858a5c9ac6dc991df1b65c8d2d2460e9eeb4d31a4ed4c04e2fcea46"
HUD_PATCHES = (
    # Route missing VR hands and unresolved gloves to the status update.
    (0x0bdb7c, bytes.fromhex("0f 84 4b 17 00 00"), bytes.fromhex("0f 84 78 12 00 00")),
    (0x0bdbf9, bytes.fromhex("0f 84 16 13 00 00"), bytes.fromhex("0f 84 fb 11 00 00")),
    (0x0bf030, bytes.fromhex("e9 e0 fe ff ff"), bytes.fromhex("e9 c5 fd ff ff")),
    # Feed the existing heart renderer and resin label from the local pawn's
    # GetHealth() and m_nCraftingCurrency, without looking through a VR hand.
    (0x0bee07, bytes.fromhex("41 8b 96 88 09 00 00 b8 ff 7f 00 00 4c 8b 05 be 6f f5 00 8b ca 81 e1 ff 7f 00 00 "
                            "83 fa ff 0f 45 c1 81 e2 00 80 ff ff 0b c2 83 f8 fd"),
     bytes.fromhex("48 8b 4d 80 48 8b 01 ff 90 20 05 00 00 8b d0 48 8b ce e8 b2 63 17 00 "
                   "48 8b 45 80 8b 98 44 2b 00 00 eb 4c") + b"\x90" * 9),
    # Reuse the skipped VR resin lookup for the NoVR visibility check. Hide
    # the HUD during startup and all-HUD suppression (hidehud bits 32 and 4).
    (0x0bee43, bytes.fromhex("4d 8b 44 c8 18 4d 85 c0 74 26 8b ca 81 e1 ff 01 00 00 48 6b d1 78 "
                            "49 03 d0 74 15 39 42 10 75 10"),
     bytes.fromhex("48 8b 05 4e 71 fc 00 48 85 c0 0f 84 7e 04 00 00 f6 40 58 24 0f 85 74 04 00 00 "
                   "e9 60 04 00 00 90")),
    # A missing glove path never saved a pointer in this stack slot.
    (0x0bef10, bytes.fromhex("4c 8b 7c 24 70"), bytes.fromhex("4d 31 ff 66 90")),
    # Replace the glove requirement and keep the original HUD size check.
    (0x0bf2bd, bytes.fromhex("4d 85 ff 74 0f"), bytes.fromhex("e9 81 fb ff ff")),
    (0x70e344, bytes.fromhex("74 14"), bytes.fromhex("eb 14")),
    (0x70e39c, bytes.fromhex("41 ff 90 70 01 00 00"), bytes.fromhex("e8 4f d9 2d 00 66 90")),
    (0x70e3ab, bytes.fromhex("41 ff 90 68 01 00 00"), bytes.fromhex("e8 e0 d8 2d 00 66 90")),
    # NoVR's weapon definitions leave the ammo glyph blank. Keep the two
    # counts and skip the separate pass that draws the clipped placeholder.
    (0x70ec48, bytes.fromhex("0f 84 fb 00 00 00"), bytes.fromhex("e9 fc 00 00 00 90")),
)


def launcher_processes(pid):
    """Follow the owned launch through UMU and its Wine runtime."""
    pending = [pid]
    seen = set()
    while pending:
        process = pending.pop()
        if process in seen:
            continue
        seen.add(process)
        proc = Path("/proc") / str(process)
        yield proc
        for children in (proc / "task").glob("*/children"):
            try:
                pending.extend(map(int, children.read_text().split()))
            except (OSError, ValueError):
                continue


class PatchRollbackError(RuntimeError):
    """The owned game cannot resume after an unverified instruction rollback."""


def write_novr_patches(fd, base, patches):
    pending = []
    for rva, original, replacement in patches:
        location = base + rva
        instruction = os.pread(fd, len(original), location)
        if instruction == original:
            pending.append((location, original, replacement))
        elif instruction != replacement:
            return False
    applied = []
    try:
        for location, original, replacement in pending:
            changed = [i for i, (old, new) in enumerate(zip(original, replacement)) if old != new]
            first, last = changed[0], changed[-1] + 1
            payload = replacement[first:last]
            applied.append((location + first, original[first:last]))
            written = os.pwrite(fd, payload, location + first)
            if written != len(payload) or os.pread(fd, len(original), location) != replacement:
                raise OSError("the NoVR instruction replacement could not be verified")
    except OSError as error:
        rollback_ok = True
        for location, original in reversed(applied):
            try:
                if os.pwrite(fd, original, location) != len(original) or os.pread(fd, len(original), location) != original:
                    rollback_ok = False
            except OSError:
                rollback_ok = False
        if not rollback_ok:
            raise PatchRollbackError("NoVR patch rollback could not be verified") from error
        raise
    return True


def fix_novr_process(proc, module, identity, patches):
    """Apply a group of checked instruction replacements to an owned NoVR game."""
    if (proc / "comm").read_text().strip() != "hlvr.exe":
        return False
    arguments = (proc / "cmdline").read_bytes().split(b'\0')
    if b'-novr' not in arguments:
        return False

    for line in (proc / "maps").read_text().splitlines():
        address, _permissions, offset, device, inode, *path = line.split(maxsplit=5)
        major, minor = (int(value, 16) for value in device.split(":"))
        if offset != "00000000" or (major, minor, int(inode)) != identity or not path:
            continue
        if Path(path[0]) != module:
            continue
        base = int(address.split("-", 1)[0], 16)
        with (proc / "mem").open("r+b", buffering=0) as memory:
            pid = int(proc.name)
            if (proc / "stat").read_text().rsplit(")", 1)[1].split()[0] in ("T", "t"):
                return False
            resume = True
            os.kill(pid, signal.SIGSTOP)
            try:
                deadline = time.monotonic() + 0.25
                while time.monotonic() < deadline:
                    threads = list((proc / "task").glob("*/stat"))
                    if threads and all(thread.read_text().rsplit(")", 1)[1].split()[0] in ("T", "t", "Z")
                                       for thread in threads):
                        return write_novr_patches(memory.fileno(), base, patches)
                    time.sleep(0.002)
            except PatchRollbackError:
                resume = False
                try:
                    os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                raise
            finally:
                if resume:
                    os.kill(pid, signal.SIGCONT)
            return False
    return False


def launch(game_dir, command):
    if "-novr" not in command:
        os.execvpe(command[0], command, os.environ)

    modules = game_dir / "game/hlvr/bin/win64"
    fixes = (
        ("weapon origins", modules / "server.dll", WEAPON_SERVER_HASH, WEAPON_ORIGIN_PATCHES),
        ("empty weapon switching", modules / "server.dll", WEAPON_SERVER_HASH,
         (EMPTY_WEAPON_SWITCH_PATCH,)),
        ("empty weapon selection", modules / "client.dll", HUD_CLIENT_HASH,
         (EMPTY_WEAPON_SELECTION_PATCH,)),
        ("gameplay HUD", modules / "client.dll", HUD_CLIENT_HASH, HUD_PATCHES),
    )
    pending = {}
    identities = {}
    for label, module, expected, patches in fixes:
        if module not in identities:
            identities[module] = None
            try:
                with module.open("rb") as file:
                    file_stat = os.fstat(file.fileno())
                    if hashlib.sha256(file.read()).hexdigest() == expected:
                        identities[module] = (os.major(file_stat.st_dev), os.minor(file_stat.st_dev), file_stat.st_ino)
            except OSError:
                continue
        if (identity := identities[module]) is not None:
            pending[label] = (module, identity, patches)
    if not pending:
        os.execvpe(command[0], command, os.environ)

    if "gameplay HUD" in pending:
        command = [*command, "-novr-polymer-hud"]
    child = subprocess.Popen(command)

    def forward(signum, _frame):
        if child.poll() is None:
            child.send_signal(signum)

    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, forward)

    # UMU can spend over a minute refreshing the Wine prefix before Alyx starts.
    deadline = time.monotonic() + 180
    while pending and child.poll() is None and time.monotonic() < deadline:
        for proc in launcher_processes(child.pid):
            for label, (module, identity, patches) in list(pending.items()):
                try:
                    applied = fix_novr_process(proc, module, identity, patches)
                except OSError:
                    continue
                if applied:
                    print(f"[HLA-NoVR] {label} fix applied", file=sys.stderr, flush=True)
                    del pending[label]
            if not pending:
                break
        if pending:
            time.sleep(0.1)
    if child.poll() is None:
        for label in pending:
            print(f"[HLA-NoVR] Could not apply the {label} fix", file=sys.stderr, flush=True)
    status = child.wait()
    return status if status >= 0 else 128 - status


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game_dir", type=Path, help="directory containing the game's game/ folder")
    parser.add_argument("command", nargs=argparse.REMAINDER, help="existing Proton launch command and arguments")
    args = parser.parse_args()
    if not args.command:
        parser.error("a launch command is required")
    try:
        return launch(args.game_dir.resolve(), args.command)
    except (OSError, PatchRollbackError) as error:
        sys.exit(f"[HLA-NoVR] {error}")


if __name__ == "__main__":
    sys.exit(main())
