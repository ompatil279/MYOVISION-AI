from unittest import TestCase
from fastapi.testclient import TestClient
from .main import app


class ApiTests(TestCase):
    client = TestClient(app)

    def test_health(self):
        self.assertEqual(self.client.get("/health").json(), {"status": "ok"})

    def test_summary(self):
        result = self.client.post("/v1/summary", json=[dict(seconds=15, reps=3)] * 2)
        self.assertEqual(result.json(), dict(sessions=2, seconds=30, reps=6))

    def test_validation(self):
        for item in [dict(seconds=0, reps=1), dict(seconds=5, reps=-1),
                     dict(seconds=5, reps=1, image="data")]:
            self.assertEqual(self.client.post("/v1/summary", json=[item]).status_code, 422)

    def test_snapshot(self):
        import tempfile
        from unittest.mock import patch
        import os
        p = "/v1/snapshot"
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, MYOVISION_DATA=root, MYOVISION_SYNC_TOKEN=""):
            self.assertEqual(self.client.get(p).status_code, 503)
            os.environ["MYOVISION_SYNC_TOKEN"] = "a"*40
            for method in ["GET", "DELETE", "PUT"]:
                self.assertEqual(self.client.request(method,p).status_code, 401)
            h = {"Authorization":"Bearer "+"a"*40, "Content-Type":"application/octet-stream"}
            for size, code in [(64,204),(2049,413),(27,400)]:
                self.assertEqual(self.client.put(p, content=b"x"*size, headers=h).status_code, code)
            self.assertEqual(self.client.get(p, headers=h).content, b"x"*64)
            self.assertEqual(self.client.delete(p, headers=h).status_code, 204)
            self.assertEqual(self.client.get(p, headers=h).status_code, 404)
