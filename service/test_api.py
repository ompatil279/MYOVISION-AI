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
