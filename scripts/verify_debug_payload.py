"""Compare a packaged Flutter debug build against its host and assembly output."""

import argparse
import hashlib
from pathlib import Path
from zipfile import ZipFile


def digest(source):
    return hashlib.file_digest(source, "sha256").digest()


def verify(apk, host, output):
    prefix = "assets/flutter_assets/"
    with ZipFile(apk) as app, ZipFile(host) as original:
        names = set(app.namelist())
        # The CI host may omit JAR signatures that apksigner adds locally.
        metadata = {"META-INF/ANDROIDD.RSA", "META-INF/ANDROIDD.SF", "META-INF/MANIFEST.MF"}
        if (len(names) != len(app.namelist())
                or len(set(original.namelist())) != len(original.namelist())
                or names - metadata != set(original.namelist()) - metadata):
            raise ValueError("Unexpected ZIP inventory")
        kernel = prefix + "kernel_blob.bin"
        if kernel not in names or app.getinfo(kernel).file_size == 0:
            raise ValueError("Missing debug kernel")
        for name in sorted(names):
            # Signing metadata is regenerated. Verify signatures with apksigner.
            if name in metadata:
                continue
            if name.startswith(prefix):
                relative = Path(name.removeprefix("assets/"))
                if relative.is_absolute() or ".." in relative.parts:
                    raise ValueError("Invalid asset path")
                reference = (output / relative).open("rb")
            else:
                reference = original.open(name)
            with reference, app.open(name) as packaged:
                if digest(packaged) != digest(reference):
                    raise ValueError(f"Payload mismatch in {name}")
        with original.open(kernel) as old, app.open(kernel) as new:
            if digest(old) == digest(new):
                raise ValueError("Unchanged host kernel")
        print(f"Checked {len(names)} ZIP names, compared non-signature content and confirmed new debug kernel")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ["apk", "host", "output"]:
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    verify(args.apk, args.host, args.output)
