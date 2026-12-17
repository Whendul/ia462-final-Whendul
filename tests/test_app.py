import io
import json
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "final" / "app"))
from app import app


class ReleaseCheck(unittest.TestCase):
    def test_read_only_health_contract(self):
        with app.test_client() as client, redirect_stdout(io.StringIO()):
            self.assertEqual(client.get("/").json["health"], "/health")
            self.assertEqual(client.get("/health").json, {"status": "ok"})
            self.assertEqual(client.post("/health").status_code, 405)
            self.assertEqual(client.get("/missing").status_code, 404)
            self.assertEqual(client.get("/").headers["Cache-Control"], "no-store")

    def test_unknown_input_stays_out_of_telemetry(self):
        seen = io.StringIO()
        with app.test_client() as client, redirect_stdout(seen):
            client.get("/private-marker?token=demo-value", headers={"Authorization": "Bearer demo-value"})
        self.assertNotIn("private-marker", seen.getvalue())
        self.assertNotIn("demo-value", seen.getvalue())
        log = json.loads(seen.getvalue())
        self.assertEqual((log["route"], log["status"]), ("unknown", 404))


if __name__ == "__main__":
    unittest.main()
