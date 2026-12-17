"""Local release information for the IA462 container lab."""
import json
import os
import time
from datetime import datetime, timezone

from flask import Flask, g, jsonify, request
from waitress import serve

app = Flask(__name__)
app.config.update(MAX_CONTENT_LENGTH=4096)


@app.before_request
def start_clock():
    g.started = time.monotonic()


@app.after_request
def record_request(response):
    # Never record request bodies, raw paths, tokens, query strings or client addresses.
    event = {
        "time": datetime.now(timezone.utc).isoformat(),
        "service": "release-check",
        "route": request.endpoint or "unknown",
        "method": request.method if request.method in {"GET", "HEAD", "OPTIONS"} else "other",
        "status": response.status_code,
        "duration_ms": round((time.monotonic() - g.started) * 1000, 2),
    }
    print(json.dumps(event, separators=(",", ":")), flush=True)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Cache-Control"] = "no-store"
    return response


@app.get("/")
def index():
    return jsonify(service="release-check", health="/health", user_id=os.geteuid())


@app.get("/health")
def health():
    return jsonify(status="ok")


if __name__ == "__main__":
    serve(app, host="0.0.0.0", port=8080, threads=2, max_request_body_size=4096,
          max_request_header_size=8192, expose_tracebacks=False, ident="release-check")
