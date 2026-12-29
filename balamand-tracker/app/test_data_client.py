import tempfile
import unittest
from pathlib import Path

import data_client


class TestSnapshotFiles(unittest.TestCase):
    def test_read_missing_file_returns_none(self):
        self.assertIsNone(data_client.read_json("does_not_exist_12345.json"))

    def test_write_then_read_roundtrip(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "snapshot.json"
            snap = {"gpa": None, "courses": [{"code": "ELEN341", "title": "Télécom"}]}
            data_client.write_json(path, snap)
            self.assertEqual(data_client.read_json(path), snap)

    def test_write_leaves_no_temp_file(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "snapshot.json"
            data_client.write_json(path, {"gpa": None})
            self.assertEqual([p.name for p in Path(d).iterdir()], ["snapshot.json"])

    def test_read_corrupt_file_returns_none(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "snapshot.json"
            path.write_text("not valid json {", encoding="utf-8")
            self.assertIsNone(data_client.read_json(path))


if __name__ == "__main__":
    unittest.main()
