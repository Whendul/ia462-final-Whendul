"""Windows entry point for the Section 3 Flask service."""
from flask import jsonify
from waitress import serve
from app import app


def windows_index():
    # Windows has no POSIX effective user ID.
    return jsonify(service="release-check", health="/health", user_id=None)


if __name__ == "__main__":
    app.view_functions["index"] = windows_index
    serve(app, host="127.0.0.1", port=5080, threads=2, max_request_body_size=4096,
          max_request_header_size=8192, expose_tracebacks=False, ident="release-check")
