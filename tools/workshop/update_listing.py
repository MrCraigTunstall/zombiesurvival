import argparse
import ctypes as C
import hashlib
import json
import os
from pathlib import Path
import sys
import time


ITEM_ID = 1357369797
APP_ID = 4000
INVALID_HANDLE = (1 << 64) - 1
DEFAULT_DLL = Path("C:/Program Files (x86)/Steam/steamapps/common/GarrysMod/bin/win64/steam_api64.dll")
API_SOURCES = [
    "https://partner.steamgames.com/doc/api/ISteamUGC",
    "https://partner.steamgames.com/doc/api/ISteamUtils#GetAPICallResult",
    "https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/public/steam/isteamugc.h",
    "https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/public/steam/isteamremotestorage.h",
    "https://github.com/ValveSoftware/Proton/blob/proton_11.0/lsteamclient/steamworks_sdk_164/steam_api.h",
    "https://github.com/ValveSoftware/Proton/blob/proton_11.0/lsteamclient/steamworks_sdk_164/isteamugc.h",
]


class QueryCompleted(C.Structure):
    _pack_ = 8
    _fields_ = [("handle", C.c_uint64), ("result", C.c_int32),
                ("returned", C.c_uint32), ("total", C.c_uint32),
                ("cached", C.c_bool), ("cursor", C.c_char * 256)]


class UpdateCompleted(C.Structure):
    _pack_ = 8
    _fields_ = [("result", C.c_int32), ("legal_agreement_required", C.c_bool),
                ("item_id", C.c_uint64)]


class DetailsPrefix(C.Structure):
    _pack_ = 8
    _fields_ = [
        ("item_id", C.c_uint64), ("result", C.c_int32), ("file_type", C.c_int32),
        ("creator_app_id", C.c_uint32), ("consumer_app_id", C.c_uint32),
        ("title", C.c_char * 129), ("description", C.c_char * 8000),
        ("owner", C.c_uint64), ("created", C.c_uint32), ("updated", C.c_uint32),
        ("added_to_list", C.c_uint32), ("visibility", C.c_int32),
        ("banned", C.c_bool), ("accepted", C.c_bool), ("tags_truncated", C.c_bool),
        ("tags", C.c_char * 1025), ("file_handle", C.c_uint64),
        ("preview_handle", C.c_uint64), ("filename", C.c_char * 260),
        ("file_size", C.c_int32), ("preview_size", C.c_int32),
        ("url", C.c_char * 256), ("votes_up", C.c_uint32),
        ("votes_down", C.c_uint32), ("score", C.c_float), ("children_count", C.c_uint32),
    ]


def text(value):
    return bytes(value).split(b"\0", 1)[0].decode("utf-8", errors="strict")


def required(value, label):
    if not value:
        raise RuntimeError(label + " failed")
    return value


class SteamSession:
    def __init__(self, dll, timeout):
        if sys.platform != "win32" or C.sizeof(C.c_void_p) != 8:
            raise RuntimeError("Use 64-bit Python on Windows")
        if C.sizeof(QueryCompleted) != 280 or C.sizeof(UpdateCompleted) != 16:
            raise RuntimeError("Steam callback ABI sizes differ from the reviewed Windows layout")
        self.timeout = timeout
        self.directory = os.add_dll_directory(str(dll.parent))
        self.library = C.CDLL(str(dll))
        self.initialized = False
        self.functions = {}
        specs = {
            "SteamAPI_InitFlat": (C.c_int32, [C.c_char_p]),
            "SteamAPI_Shutdown": (None, []),
            "SteamAPI_RunCallbacks": (None, []),
            "SteamAPI_SteamUGC_v021": (C.c_void_p, []),
            "SteamAPI_SteamUtils_v010": (C.c_void_p, []),
            "SteamAPI_SteamUser_v023": (C.c_void_p, []),
            "SteamAPI_ISteamUtils_GetAppID": (C.c_uint32, [C.c_void_p]),
            "SteamAPI_ISteamUser_BLoggedOn": (C.c_bool, [C.c_void_p]),
            "SteamAPI_ISteamUser_GetSteamID": (C.c_uint64, [C.c_void_p]),
            "SteamAPI_ISteamUtils_IsAPICallCompleted": (C.c_bool, [C.c_void_p, C.c_uint64, C.POINTER(C.c_bool)]),
            "SteamAPI_ISteamUtils_GetAPICallResult": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_void_p, C.c_int, C.c_int, C.POINTER(C.c_bool)]),
            "SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest": (C.c_uint64, [C.c_void_p, C.POINTER(C.c_uint64), C.c_uint32]),
            "SteamAPI_ISteamUGC_SendQueryUGCRequest": (C.c_uint64, [C.c_void_p, C.c_uint64]),
            "SteamAPI_ISteamUGC_ReleaseQueryUGCRequest": (C.c_bool, [C.c_void_p, C.c_uint64]),
            "SteamAPI_ISteamUGC_SetReturnLongDescription": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_bool]),
            "SteamAPI_ISteamUGC_SetReturnAdditionalPreviews": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_bool]),
            "SteamAPI_ISteamUGC_SetReturnChildren": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_bool]),
            "SteamAPI_ISteamUGC_SetAllowCachedResponse": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32]),
            "SteamAPI_ISteamUGC_GetQueryUGCResult": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32, C.c_void_p]),
            "SteamAPI_ISteamUGC_GetQueryUGCPreviewURL": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32, C.c_char_p, C.c_uint32]),
            "SteamAPI_ISteamUGC_GetQueryUGCChildren": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32, C.POINTER(C.c_uint64), C.c_uint32]),
            "SteamAPI_ISteamUGC_GetQueryUGCNumAdditionalPreviews": (C.c_uint32, [C.c_void_p, C.c_uint64, C.c_uint32]),
            "SteamAPI_ISteamUGC_GetQueryUGCAdditionalPreview": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32, C.c_uint32, C.c_char_p, C.c_uint32, C.c_char_p, C.c_uint32, C.POINTER(C.c_int32)]),
            "SteamAPI_ISteamUGC_StartItemUpdate": (C.c_uint64, [C.c_void_p, C.c_uint32, C.c_uint64]),
            "SteamAPI_ISteamUGC_SetItemUpdateLanguage": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_char_p]),
            "SteamAPI_ISteamUGC_SetItemDescription": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_char_p]),
            "SteamAPI_ISteamUGC_UpdateItemPreviewFile": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32, C.c_char_p]),
            "SteamAPI_ISteamUGC_AddItemPreviewFile": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_char_p, C.c_int32]),
            "SteamAPI_ISteamUGC_RemoveItemPreview": (C.c_bool, [C.c_void_p, C.c_uint64, C.c_uint32]),
            "SteamAPI_ISteamUGC_SubmitItemUpdate": (C.c_uint64, [C.c_void_p, C.c_uint64, C.c_char_p]),
        }
        for name, (result, arguments) in specs.items():
            function = getattr(self.library, name)
            function.restype, function.argtypes = result, arguments
            self.functions[name] = function
        for key in ("SteamAppId", "SteamGameId"):
            if key in os.environ and os.environ[key] != str(APP_ID):
                raise RuntimeError(key + " is already set to another application")
            os.environ[key] = str(APP_ID)
        error = C.create_string_buffer(1024)
        initialized = self.call("SteamAPI_InitFlat", error)
        if initialized != 0:
            self.directory.close()
            raise RuntimeError("SteamAPI_InitFlat failed with result " + str(initialized) + ": " + text(error))
        self.initialized = True
        try:
            self.ugc = required(self.call("SteamAPI_SteamUGC_v021"), "SteamUGC_v021")
            self.utils = required(self.call("SteamAPI_SteamUtils_v010"), "SteamUtils_v010")
            self.user = required(self.call("SteamAPI_SteamUser_v023"), "SteamUser_v023")
            if self.call("SteamAPI_ISteamUtils_GetAppID", self.utils) != APP_ID:
                raise RuntimeError("Steam session application is not Garry's Mod")
            required(self.call("SteamAPI_ISteamUser_BLoggedOn", self.user), "Existing signed-in Steam session")
            self.owner = self.call("SteamAPI_ISteamUser_GetSteamID", self.user)
        except BaseException:
            self.close()
            raise

    def call(self, name, *arguments):
        return self.functions[name](*arguments)

    def ugc_call(self, name, *arguments):
        return self.call("SteamAPI_ISteamUGC_" + name, self.ugc, *arguments)

    def wait(self, handle, structure, callback):
        required(handle, "Steam asynchronous call")
        deadline = time.monotonic() + self.timeout
        failed = C.c_bool()
        while time.monotonic() < deadline:
            self.call("SteamAPI_RunCallbacks")
            if self.call("SteamAPI_ISteamUtils_IsAPICallCompleted", self.utils, handle, C.byref(failed)):
                if failed.value:
                    raise RuntimeError("Steam asynchronous call reported I/O failure")
                result = structure()
                required(self.call("SteamAPI_ISteamUtils_GetAPICallResult", self.utils, handle,
                                   C.byref(result), C.sizeof(result), callback, C.byref(failed)), "Steam callback readback")
                if failed.value or result.result != 1:
                    raise RuntimeError("Steam callback failed with result " + str(result.result))
                return result
            time.sleep(0.05)
        raise TimeoutError("Steam asynchronous call exceeded its deadline")

    def inspect(self):
        ids = (C.c_uint64 * 1)(ITEM_ID)
        query = self.ugc_call("CreateQueryUGCDetailsRequest", ids, 1)
        if query in (0, INVALID_HANDLE):
            raise RuntimeError("Steam rejected the existing-item query")
        try:
            for option in ("SetReturnLongDescription", "SetReturnAdditionalPreviews", "SetReturnChildren"):
                required(self.ugc_call(option, query, True), option)
            required(self.ugc_call("SetAllowCachedResponse", query, 0), "Disable query caching")
            done = self.wait(self.ugc_call("SendQueryUGCRequest", query), QueryCompleted, 3401)
            if done.handle != query or done.returned != 1:
                raise RuntimeError("Steam query returned an unexpected item count or handle")
            storage = C.create_string_buffer(65536)
            required(self.ugc_call("GetQueryUGCResult", query, 0, storage), "Item details")
            details = DetailsPrefix.from_buffer(storage)
            if details.result != 1 or details.item_id != ITEM_ID or details.consumer_app_id != APP_ID:
                raise RuntimeError("Steam returned the wrong item or application")
            if details.children_count > 128:
                raise RuntimeError("Item dependency count exceeds the inspection bound")
            children = (C.c_uint64 * max(1, details.children_count))()
            if details.children_count:
                required(self.ugc_call("GetQueryUGCChildren", query, 0, children, details.children_count), "Required items")
            preview = C.create_string_buffer(4096)
            required(self.ugc_call("GetQueryUGCPreviewURL", query, 0, preview, len(preview)), "Primary preview URL")
            count = self.ugc_call("GetQueryUGCNumAdditionalPreviews", query, 0)
            if count > 64:
                raise RuntimeError("Gallery count exceeds the inspection bound")
            gallery = []
            for index in range(count):
                url, filename, kind = C.create_string_buffer(4096), C.create_string_buffer(4096), C.c_int32()
                required(self.ugc_call("GetQueryUGCAdditionalPreview", query, 0, index, url,
                                      len(url), filename, len(filename), C.byref(kind)), "Gallery preview")
                gallery.append({"index": index, "type": kind.value, "filename": text(filename), "url": text(url)})
            return {"id": str(details.item_id), "owner": str(details.owner),
                    "signedInOwner": str(self.owner), "ownerMatches": details.owner == self.owner,
                    "creatorAppID": details.creator_app_id, "consumerAppID": details.consumer_app_id,
                    "title": text(details.title), "description": text(details.description),
                    "visibility": details.visibility, "banned": details.banned, "updated": details.updated,
                    "previewURL": text(preview), "children": [str(children[i]) for i in range(details.children_count)],
                    "additionalPreviews": gallery}
        finally:
            self.ugc_call("ReleaseQueryUGCRequest", query)

    def close(self):
        if self.initialized:
            self.call("SteamAPI_Shutdown")
            self.initialized = False
        self.directory.close()


def read_gallery(paths):
    if paths is None:
        return None
    if len(paths) > 16:
        raise ValueError("At most sixteen gallery images are supported")
    images = []
    for raw in paths:
        path = Path(raw).resolve(strict=True)
        data = path.read_bytes()
        if path.suffix.lower() not in (".jpg", ".jpeg") or not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9"):
            raise ValueError("Gallery inputs must be complete JPEG files")
        if not 0 < len(data) < 1000000:
            raise ValueError("Each gallery JPEG must be smaller than 1,000,000 bytes")
        images.append({"path": str(path), "filename": path.name, "bytes": len(data),
                       "sha256": hashlib.sha256(data).hexdigest()})
    if len({row["filename"].casefold() for row in images}) != len(images):
        raise ValueError("Gallery image filenames must be unique")
    return images


def update(session, before, description, gallery, changes, emit):
    if not before["ownerMatches"] or before["banned"]:
        raise RuntimeError("The signed-in owner must own the unbanned existing item")
    existing = before["additionalPreviews"]
    if gallery is not None and any(row["type"] != 0 for row in existing):
        raise RuntimeError("Gallery contains non-image previews requiring a specific preservation plan")
    handle = session.ugc_call("StartItemUpdate", APP_ID, ITEM_ID)
    if handle in (0, INVALID_HANDLE):
        raise RuntimeError("Steam rejected the existing-item update")
    required(session.ugc_call("SetItemUpdateLanguage", handle, b"english"), "Update language")
    if description is not None:
        required(session.ugc_call("SetItemDescription", handle, description.encode("utf-8")), "Item description")
    if gallery is not None:
        for index, image in enumerate(gallery):
            data = Path(image["path"]).read_bytes()
            if hashlib.sha256(data).hexdigest() != image["sha256"]:
                raise RuntimeError("Gallery image changed after validation")
            arguments = (handle, index, os.fsencode(image["path"])) if index < len(existing) else (handle, os.fsencode(image["path"]), 0)
            method = "UpdateItemPreviewFile" if index < len(existing) else "AddItemPreviewFile"
            required(session.ugc_call(method, *arguments), method)
        for index in range(len(existing) - 1, len(gallery) - 1, -1):
            required(session.ugc_call("RemoveItemPreview", handle, index), "Remove superseded gallery preview")
    emit("prepared", {"before": before, "description": description, "gallery": gallery, "changes": changes})
    call = session.ugc_call("SubmitItemUpdate", handle, changes.encode("utf-8"))
    emit("submitted", {"call": str(call), "item": str(ITEM_ID)})
    done = session.wait(call, UpdateCompleted, 3404)
    emit("callback", {"item": str(done.item_id), "result": done.result,
                      "legalAgreementRequired": done.legal_agreement_required})
    if done.item_id != ITEM_ID or done.legal_agreement_required:
        raise RuntimeError("Steam requires owner review of the submitted item result")
    after = session.inspect()
    matches = (description is None or after["description"].replace("\r\n", "\n") == description.replace("\r\n", "\n"))
    preserved = ("children", "owner", "title", "visibility", "banned", "previewURL", "creatorAppID", "consumerAppID")
    matches = matches and all(after[key] == before[key] for key in preserved)
    if gallery is not None:
        matches = matches and [row["filename"] for row in after["additionalPreviews"]] == [row["filename"] for row in gallery]
    emit("readback", {"after": after, "matches": matches})
    if not matches:
        raise RuntimeError("Update callback succeeded but listing readback needs review")
    return after


def main():
    parser = argparse.ArgumentParser(description="Inspect or explicitly update the existing Zombie Survival gamemode Workshop listing")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--inspect", action="store_true")
    mode.add_argument("--apply", action="store_true")
    parser.add_argument("--dll", type=Path, default=DEFAULT_DLL)
    parser.add_argument("--description", type=Path)
    parser.add_argument("--gallery", nargs="+")
    parser.add_argument("--changes", default="Updated interface presentation and Workshop screenshots")
    parser.add_argument("--receipt", type=Path)
    parser.add_argument("--timeout", type=int, default=90)
    args = parser.parse_args()
    if not 5 <= args.timeout <= 300:
        parser.error("Timeout must be between five and 300 seconds")
    if args.apply and (not args.receipt or not (args.description or args.gallery)):
        parser.error("Apply requires a new --receipt path and --description or --gallery")
    description = args.description.read_text(encoding="utf-8-sig") if args.description else None
    if description is not None and ("\0" in description or len(description.encode("utf-8")) >= 8000):
        parser.error("Description must be UTF-8 text shorter than 8000 bytes without NUL")
    if "\0" in args.changes or len(args.changes.encode("utf-8")) >= 8000:
        parser.error("Change note exceeds the Steam bound or contains NUL")
    gallery = read_gallery(args.gallery)
    receipt = args.receipt.open("x", encoding="utf-8", newline="\n") if args.receipt else None
    session = None
    def emit(phase, value):
        row = {"phase": phase, "utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), **value}
        if receipt:
            receipt.write(json.dumps(row, ensure_ascii=False) + "\n")
            receipt.flush()
            os.fsync(receipt.fileno())
    try:
        emit("started", {"mode": "apply" if args.apply else "inspect", "item": str(ITEM_ID), "sources": API_SOURCES})
        session = SteamSession(args.dll.resolve(strict=True), args.timeout)
        before = session.inspect()
        emit("inspection", {"item": before})
        result = update(session, before, description, gallery, args.changes, emit) if args.apply else before
        emit("complete", {"applied": args.apply, "item": result})
        print(json.dumps({"applied": args.apply, "item": result}, ensure_ascii=True, indent=2))
    except BaseException as error:
        emit("failed", {"error": str(error)})
        raise
    finally:
        if session:
            session.close()
        if receipt:
            receipt.close()


if __name__ == "__main__":
    main()
