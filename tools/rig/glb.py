"""Reads the one mesh and its pictures out of a GLB file."""
import io
import json
import struct

import numpy as np
from PIL import Image

KIND = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    """`at`, `uv`, `tri`, and `pictures` by their role: colour, normal."""

    def __init__(self, path):
        data = open(path, "rb").read()
        head, blob, at = None, None, 12
        while at < len(data):
            size, kind = struct.unpack("<II", data[at:at + 8])
            part = data[at + 8:at + 8 + size]
            if kind == 0x4E4F534A:
                head = json.loads(part)
            elif kind == 0x004E4942:
                blob = part
            at += 8 + size

        def read(i):
            a = head["accessors"][i]
            view = head["bufferViews"][a["bufferView"]]
            kind, wide = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
            step = view.get("byteStride") or kind.itemsize * wide
            start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
            raw = np.frombuffer(blob, np.uint8, step * (a["count"] - 1) + kind.itemsize * wide, start)
            rows = np.lib.stride_tricks.as_strided(raw, (a["count"], kind.itemsize * wide), (step, 1))
            return np.ascontiguousarray(rows).view(kind).reshape(a["count"], wide).copy()

        def picture(i):
            view = head["bufferViews"][head["images"][head["textures"][i]["source"]]["bufferView"]]
            start = view.get("byteOffset", 0)
            return np.asarray(Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB"))

        meshes = [p for m in head["meshes"] for p in m["primitives"]]
        assert len(meshes) == 1, "expected one mesh, found %d" % len(meshes)
        mesh = meshes[0]
        got = mesh["attributes"]
        self.at = read(got["POSITION"]).astype(np.float64)
        self.uv = read(got["TEXCOORD_0"]).astype(np.float64)
        self.tri = read(mesh["indices"]).reshape(-1, 3).astype(np.int64)
        self.pictures = {}
        material = head["materials"][mesh["material"]]
        paint = material.get("pbrMetallicRoughness", {})
        if "baseColorTexture" in paint:
            self.pictures["colour"] = picture(paint["baseColorTexture"]["index"])
        if "normalTexture" in material:
            self.pictures["normal"] = picture(material["normalTexture"]["index"])
