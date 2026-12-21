"""yt-dlp bridge for Aone. Kotlin calls these functions through Chaquopy.

Every function returns a JSON string; errors are raised (Chaquopy turns them into PyException).
The YoutubeDL objects are created once and reused: staying warm is what makes lookups fast.
"""
import importlib
import json
import os
import queue
import sys
import threading
import zipfile

yt_dlp = None  # loaded by init(): the downloaded update if it works, else the bundled copy

_BASE = {"quiet": True, "no_warnings": True, "noprogress": True, "socket_timeout": 10}
_AUDIO = "bestaudio[ext=m4a]/bestaudio"

_lock = threading.RLock()
_search_lock = threading.RLock()
_search_ydl = None
_resolvers = None  # pool: lookups of different songs run side by side
_POOL = 3


def init(update_zip=None):
    """Load yt-dlp once, preferring update_zip (the official zipapp). Returns the loaded version."""
    global yt_dlp
    with _lock:
        if yt_dlp is not None:
            return yt_dlp.version.__version__
        if update_zip and os.path.exists(update_zip):
            sys.path.insert(0, update_zip)
            try:
                m = importlib.import_module("yt_dlp")
                importlib.import_module("yt_dlp.version")
                if not hasattr(m, "YoutubeDL"):
                    raise ImportError("update has no YoutubeDL")
                yt_dlp = m
                return m.version.__version__
            except Exception:
                sys.path.remove(update_zip)
                for k in [k for k in sys.modules if k == "yt_dlp" or k.startswith("yt_dlp.")]:
                    del sys.modules[k]
                importlib.invalidate_caches()
        yt_dlp = importlib.import_module("yt_dlp")
        importlib.import_module("yt_dlp.version")
        return yt_dlp.version.__version__


def valid_update(path):
    """True when path is a zip that contains the yt_dlp package (the release file has a shebang prefix)."""
    try:
        with zipfile.ZipFile(path) as z:
            return "yt_dlp/__init__.py" in z.namelist()
    except Exception:
        return False


def version():
    return init()


def warm():
    global _search_ydl
    init()
    with _lock:
        if _search_ydl is None:
            _search_ydl = yt_dlp.YoutubeDL({**_BASE, "extract_flat": True, "noplaylist": True})
    _resolver_pool()


def _new_resolver():
    return yt_dlp.YoutubeDL({**_BASE, "format": _AUDIO, "noplaylist": True, "skip_download": True})


def _resolver_pool():
    global _resolvers
    with _lock:
        if _resolvers is None:
            _resolvers = queue.Queue()
            for _ in range(_POOL):
                _resolvers.put(_new_resolver())
        return _resolvers


def _watch(video_id):
    return f"https://www.youtube.com/watch?v={video_id}"


def _thumb(video_id):
    return f"https://i.ytimg.com/vi/{video_id}/mqdefault.jpg"


def _codec(acodec):
    a = (acodec or "").lower()
    if a.startswith("mp4a") or a == "aac":
        return "AAC"
    if a == "opus":
        return "OPUS"
    return a.upper() or None


def _artist_of(e):
    # YouTube sometimes omits the channel in search results; "Artist - Song" titles still name the artist.
    title = e.get("title") or ""
    return (e.get("artist") or e.get("uploader") or e.get("channel")
            or (title.split(" - ", 1)[0].strip() if " - " in title else None) or "Unknown Artist")


def search(query, limit=10):
    warm()
    with _search_lock:
        res = _search_ydl.extract_info(f"ytsearch{int(limit)}:{query}", download=False)
    return json.dumps([_track(e) for e in (res or {}).get("entries") or [] if e and e.get("id")])


def _track(e):
    return {
        "id": e["id"],
        "title": e.get("title") or "Unknown Track",
        "artist": _artist_of(e),
        "duration": int(e.get("duration") or 0),
        "thumbnail": _thumb(e["id"]),
    }


def related(video_id, limit=15):
    """Songs from YouTube's Mix for video_id (what Autoplay appends). The seed and duplicates are removed."""
    init()
    url = f"https://www.youtube.com/watch?v={video_id}&list=RD{video_id}"
    with yt_dlp.YoutubeDL({**_BASE, "extract_flat": True, "playlistend": int(limit) + 1}) as ydl:
        res = ydl.extract_info(url, download=False)
    out, seen = [], {video_id}
    for e in (res or {}).get("entries") or []:
        if e and e.get("id") and e["id"] not in seen:
            seen.add(e["id"])
            out.append(_track(e))
    return json.dumps(out[: int(limit)])


def resolve(video_id, fmt=None):
    """fmt: yt-dlp format string (Settings quality); None = the default (best m4a)."""
    init()
    pool = _resolver_pool()
    ydl = pool.get()
    default_selector = ydl.format_selector
    try:
        if fmt:
            ydl.format_selector = ydl.build_format_selector(fmt)
        i = ydl.extract_info(_watch(video_id), download=False)
    finally:
        ydl.format_selector = default_selector
        pool.put(ydl)
    return json.dumps({
        "id": i["id"],
        "title": i.get("title") or "Unknown Track",
        "artist": _artist_of(i),
        "duration": int(i.get("duration") or 0),
        "thumbnail": _thumb(i["id"]),
        "url": i["url"],
        "ext": i.get("ext") or "m4a",
        "acodec": _codec(i.get("acodec")),
        "abr": int(round(i.get("abr") or 0)),
        "filesize": i.get("filesize") or i.get("filesize_approx"),
        "headers": i.get("http_headers") or {},
    })


def download(video_id, out_dir, progress, fmt=None):
    init()
    def hook(d):
        if progress is not None and d.get("status") == "downloading":
            progress.onProgress(int(d.get("downloaded_bytes") or 0),
                                int(d.get("total_bytes") or d.get("total_bytes_estimate") or 0))

    opts = {**_BASE, "format": fmt or _AUDIO, "noplaylist": True,
            "outtmpl": os.path.join(out_dir, "%(id)s.%(ext)s"), "progress_hooks": [hook]}
    with yt_dlp.YoutubeDL(opts) as ydl:
        i = ydl.extract_info(_watch(video_id), download=True)
        path = i.get("requested_downloads", [{}])[0].get("filepath") or ydl.prepare_filename(i)
    return json.dumps({
        "path": path,
        "acodec": _codec(i.get("acodec")),
        "abr": int(round(i.get("abr") or 0)),
        "size": os.path.getsize(path),
    })

