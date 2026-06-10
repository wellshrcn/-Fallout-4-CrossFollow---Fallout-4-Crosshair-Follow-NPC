#!/usr/bin/env python3
"""Build CrossFollow-Dev.esp with FollowQuest + Travel Package (no FO4Edit GUI)."""

from __future__ import annotations

import struct
from pathlib import Path

from bethkit import Game, Plugin
from bethkit.plugin.writer import PluginWriter, WritableGroup, WritableRecord

MASTER = Path(r"D:\f4\steam\steamapps\common\Fallout 4\Data\Fallout4.esm")
OUTPUT = Path(r"D:\f4\Mod Organizer 2\mods\CrossFollow-Dev\CrossFollow-Dev.esp")

QUEST_EDID = "MyMod_FollowQuest"
QUEST_FULL = "MyMod Follow NPC"
SCRIPT_NAME = "User:MyMod:FollowQuest"
PACK_EDID = "MyMod_FollowTravelPack"
ALIAS_PLAYER_EDID = "MyMod_PlayerAlias"
ALIAS_MARKER_EDID = "MyMod_FollowMarkerAlias"
ALIAS_PLAYER_ID = 10
ALIAS_MARKER_ID = 11
STAGE_FOLLOWING = 10
PACK_FORM_ID = 0x00000800
QUEST_FORM_ID = 0x00000801
TRAVEL_TEMPLATE_ID = 0x249038


def u32(value: int) -> bytes:
    return struct.pack("<I", value)


def u16(value: int) -> bytes:
    return struct.pack("<H", value)


def f32(value: float) -> bytes:
    return struct.pack("<f", value)


def zstr(text: str) -> bytes:
    return text.encode("ascii") + b"\x00"


def build_vmad() -> bytes:
    name = SCRIPT_NAME.encode("ascii")
    return struct.pack("<HHHH", 6, 2, 1, len(name)) + name + b"\x00\x00\x00"


def patch_pldt_alias_data(data: bytes, alias_id: int, radius: float = 256.0) -> bytes:
    out = bytearray(data)
    if len(out) >= 12:
        struct.pack_into("<I", out, 0, 8)
        struct.pack_into("<I", out, 4, alias_id)
        struct.pack_into("<f", out, 8, radius)
    return bytes(out)


PACK_FLAGS_GOOD = (
    0x00002000   # Always Run
    | 0x00000004 # Must Complete
    | 0x00000002 # Must Reach Location
    | 0x00040000 # Allow Swimming
    | 0x00080000 # Allow Falls
    | 0x08000000 # No Combat Alert
)


def patch_pkdt_flags(data: bytes) -> bytes:
    """Replace PKDT general flags while keeping type/interrupt/speed intact."""
    out = bytearray(data)
    if len(out) >= 4:
        struct.pack_into("<I", out, 0, PACK_FLAGS_GOOD)
    return bytes(out)


def clone_pack_subrecords(template) -> list[tuple[bytes, bytes]]:
    subs: list[tuple[bytes, bytes]] = []
    for sr in template:
        data = sr.raw_bytes
        if sr.signature == b"EDID":
            data = zstr(PACK_EDID)
        elif sr.signature == b"PKDT":
            data = patch_pkdt_flags(data)
        subs.append((sr.signature, data))
    return subs


def build_ctda_get_stage(stage: int) -> bytes:
    # FO4 CTDA layout copied from vanilla FollowPlayer packs (GetStage ==).
    data = bytearray.fromhex(
        "004906410000803f3b00000000000000000000000000000000000000ffffffff"
    )
    struct.pack_into("<f", data, 12, float(stage))
    struct.pack_into("<I", data, 16, QUEST_FORM_ID)
    return bytes(data)


def build_quest_record(pack_form_id: int) -> WritableRecord:
    rec = WritableRecord.new("QUST", form_id=QUEST_FORM_ID)
    rec.add_subrecord("EDID", zstr(QUEST_EDID))
    rec.add_subrecord("VMAD", build_vmad())
    rec.add_subrecord("FULL", zstr(QUEST_FULL))
    # DNAM: 8 bytes — flags(1) priority(1) pad(2) delay(4)
    # flag 0x01 = Start Game Enabled
    rec.add_subrecord("DNAM",
        struct.pack("<B", 0x01)      # flags: Start Game Enabled
        + struct.pack("<B", 60)      # priority
        + bytes([0, 0])              # pad
        + struct.pack("<f", 0.0))    # quest delay
    rec.add_subrecord("NEXT", b"")
    rec.add_subrecord("ANAM", u32(2))  # alias count

    # Stage 0 (startup stage)
    rec.add_subrecord("INDX", u16(0))
    rec.add_subrecord("QSDT", bytes([1]))  # QSDT flag 1 = Start Up Stage

    # Stage 10 (following active)
    rec.add_subrecord("INDX", u16(STAGE_FOLLOWING))
    rec.add_subrecord("QSDT", bytes([0]))

    # Player alias (unique actor PlayerCharacter)
    rec.add_subrecord("ALST", u32(ALIAS_PLAYER_ID))
    rec.add_subrecord("ALID", zstr(ALIAS_PLAYER_EDID))
    rec.add_subrecord("FNAM", u32(0x00000008))  # unique actor fill
    rec.add_subrecord("ALUA", u32(0x00000007))  # PlayerCharacter
    rec.add_subrecord("ALPC", u32(pack_form_id))
    rec.add_subrecord("ALED", b"")

    # Marker alias (script ForceRefTo)
    rec.add_subrecord("ALST", u32(ALIAS_MARKER_ID))
    rec.add_subrecord("ALID", zstr(ALIAS_MARKER_EDID))
    rec.add_subrecord("FNAM", u32(0x00000001))  # empty fill, optional
    rec.add_subrecord("ALED", b"")

    return rec


def build_pack_record(template) -> WritableRecord:
    rec = WritableRecord.new("PACK", form_id=PACK_FORM_ID)
    ctda_inserted = False
    for sig, data in clone_pack_subrecords(template):
        # Insert CTDA BEFORE procedure records (POBA/POEA/POCA)
        if not ctda_inserted and sig in (b"POBA", b"POEA", b"POCA"):
            rec.add_subrecord("CTDA", build_ctda_get_stage(STAGE_FOLLOWING))
            ctda_inserted = True
        if sig == b"PLDT" and data[:4] == struct.pack("<I", 6):
            data = patch_pldt_alias_data(data, ALIAS_MARKER_ID)
        rec.add_subrecord(sig.decode("ascii"), data)
    if not ctda_inserted:
        rec.add_subrecord("CTDA", build_ctda_get_stage(STAGE_FOLLOWING))
    return rec


def build_tes4() -> WritableRecord:
    rec = WritableRecord.new("TES4")
    rec.add_subrecord("HEDR", struct.pack("<fII", 0.95, 2, 0x801))
    rec.add_subrecord("CNAM", b"MYMD")
    rec.add_subrecord("SNAM", b"")
    rec.add_subrecord("MAST", zstr("Fallout4.esm"))
    return rec


def main() -> None:
    if not MASTER.is_file():
        raise SystemExit(f"Master not found: {MASTER}")

    with Plugin.open(MASTER, Game.FALLOUT4) as master:
        template = master.find_record(TRAVEL_TEMPLATE_ID)
        if template is None:
            raise SystemExit(f"Travel template not found: {TRAVEL_TEMPLATE_ID:#x}")

        pack_rec = build_pack_record(template)
        quest_rec = build_quest_record(PACK_FORM_ID)

        pack_group = WritableGroup.new("PACK")
        pack_group.add_record(pack_rec)

        quest_group = WritableGroup.new("QUST")
        quest_group.add_record(quest_rec)

        tes4 = build_tes4()
        tes4_group = WritableGroup.new("----", group_type=0)
        tes4_group.add_record(tes4)

        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        with PluginWriter(Game.FALLOUT4) as writer:
            writer.add_group(tes4_group)
            writer.add_group(quest_group)
            writer.add_group(pack_group)
            writer.write_to_file(OUTPUT)

    size = OUTPUT.stat().st_size
    print(f"Wrote {OUTPUT} ({size} bytes)")
    if size < 500:
        raise SystemExit(f"ESP too small ({size} bytes)")


if __name__ == "__main__":
    main()
