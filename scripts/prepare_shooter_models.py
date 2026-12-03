"""Stage and validate both desktop shooter models, without shipping a downloader at runtime."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine/python"))
from basketball_engine.adapters.shooter_resources import MODELS, RESOURCES, valid


def prepare(output, source=None, verify_only=False):
    import onnxruntime as ort

    if not verify_only:
        output.mkdir(parents=True, exist_ok=True)
    options = ort.SessionOptions()
    options.log_severity_level = 3
    options.intra_op_num_threads = 2
    for name, spec in MODELS.items():
        dest = output / name
        if not valid(dest, spec):
            if verify_only:
                raise ValueError(f"Missing or invalid packaged shooter model: {dest}")
            with tempfile.TemporaryDirectory(dir=output) as tmp:
                staged = Path(tmp) / name
                if source is not None:
                    shutil.copyfile(source / name, staged)
                elif curl := shutil.which("curl"):
                    # OS trust store, including managed build workstation certificates.
                    subprocess.run([curl, "--fail", "--location", "--silent", "--show-error",
                                    "--retry", "2", "--connect-timeout", "30", "--max-time", "600",
                                    "--output", str(staged), spec["url"]], check=True)
                else:
                    with urlopen(spec["url"], timeout=120) as remote, staged.open("wb") as f:
                        shutil.copyfileobj(remote, f)
                if not valid(staged, spec):
                    raise ValueError(f"Model integrity check failed: {name}. Set BHE_SHOOTER_MODEL_CACHE to a verified local model folder.")
                staged.replace(dest)
        ort.InferenceSession(str(dest), options, providers=["CPUExecutionProvider"])
        print(f"{name}  {spec['size']}  {spec['sha256']}", flush=True)
    for name in ("NOTICE.txt", "LICENSE.txt"):
        if verify_only:
            if (output / name).read_bytes() != (RESOURCES / name).read_bytes():
                raise ValueError(f"Missing or invalid packaged shooter attribution: {name}")
        else:
            shutil.copyfile(RESOURCES / name, output / name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source", type=Path, default=os.environ.get("BHE_SHOOTER_MODEL_CACHE"))
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    prepare(args.output, args.source, args.verify_only)
