from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from scripts.verify_debug_payload import verify


class PayloadCheck(unittest.TestCase):
    def test_signing_files_can_change_but_code_and_file_inventory_must_match(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            host = root / "host.apk"
            build = root / "new.apk"
            kernel = "assets/flutter_assets/kernel_blob.bin"
            (root / "flutter_assets").mkdir()
            (root / "flutter_assets/kernel_blob.bin").write_bytes(b"new")
            with ZipFile(host, "w") as archive:
                archive.writestr(kernel, b"old")
                archive.writestr("classes.dex", b"native")

            def make(**extra):
                with ZipFile(build, "w") as archive:
                    archive.writestr(kernel, b"new")
                    archive.writestr("META-INF/ANDROIDD.SF", b"metadata")
                    for name, data in {"classes.dex": b"native", **extra}.items():
                        archive.writestr(name, data)

            make()
            with redirect_stdout(StringIO()):
                verify(build, host, root)
            make(**{"classes.dex": b"different"})
            with self.assertRaisesRegex(ValueError, "Payload mismatch"):
                verify(build, host, root)
            make(**{"META-INF/other": b"extra"})
            with self.assertRaisesRegex(ValueError, "Unexpected ZIP inventory"):
                verify(build, host, root)
