#!/usr/bin/env python3
"""Build a Developer ID signed and notarised Network Modes archive."""

import json
import os
from pathlib import Path
import subprocess
import tempfile


def notary(args, credential_args):
    result = subprocess.run(
        ["xcrun", "notarytool", *args, *credential_args, "--output-format", "json"],
        capture_output=True, text=True, check=False,
    )
    if result.returncode:
        message = result.stderr.strip()
        for credential in credential_args[1::2]:
            message = message.replace(credential, "[redacted]")
        raise SystemExit(f"Apple notary service failed. {message}")
    return json.loads(result.stdout)


def credentials():
    if profile := os.environ.get("NETWORK_MODES_NOTARY_PROFILE"):
        return ["--keychain-profile", profile]
    names = ("APPLE_ID", "DEVELOPER_TEAM_ID", "APPLE_NOTARIZATION")
    if not all(os.environ.get(name) for name in names):
        raise SystemExit("Set NETWORK_MODES_NOTARY_PROFILE or the Apple notary environment credentials.")
    return [argument for flag, name in zip(("--apple-id", "--team-id", "--password"), names)
            for argument in (flag, os.environ[name])]


def package(source, archive):
    subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", source, archive], check=True)


def main():
    identity = os.environ.get("NETWORK_MODES_SIGNING_IDENTITY")
    if not identity:
        raise SystemExit("Set NETWORK_MODES_SIGNING_IDENTITY to a Developer ID Application identity.")
    credential_args = credentials()
    root = Path(__file__).resolve().parents[1]
    dist = root / "dist"
    dist.mkdir(exist_ok=True)
    destination = dist / "notarised"

    with tempfile.TemporaryDirectory(prefix=".networkmodes-notary-", dir=dist) as temporary:
        staging = Path(temporary)
        outputs = staging / "notarised"
        app = outputs / "NetworkModes.app"
        subprocess.run([root / "script/build_and_run.sh", "--build-only"], check=True, cwd=root, env={
            **os.environ, "BUILD_CONFIGURATION": "release", "NETWORK_MODES_BUILD_BUNDLE": str(app),
        })
        subprocess.run(["codesign", "--force", "--options", "runtime", "--timestamp", "--sign", identity, app],
                       check=True)
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)

        upload = staging / "submission.zip"
        package(app, upload)
        receipt = notary(["submit", upload], credential_args)
        submission = receipt["id"]
        print(f"Apple submission {submission}", flush=True)
        decision = notary(["wait", submission], credential_args)
        if decision["status"] != "Accepted":
            report = notary(["log", submission], credential_args)
            for issue in report.get("issues") or []:
                print(issue.get("message", "Unknown notarisation issue"))
            raise SystemExit(f"Apple notarisation status is {decision['status']}.")

        subprocess.run(["xcrun", "stapler", "staple", app], check=True)
        subprocess.run(["xcrun", "stapler", "validate", app], check=True)
        subprocess.run(["spctl", "--assess", "--type", "execute", "--verbose=2", app], check=True)
        package(app, outputs / "NetworkModes-macos.zip")

        previous = staging / "previous"
        if destination.exists():
            destination.rename(previous)
        try:
            outputs.rename(destination)
        except OSError:
            if previous.exists():
                previous.rename(destination)
            raise
        print(f"Apple accepted and stapled {destination / 'NetworkModes.app'}", flush=True)


if __name__ == "__main__":
    main()
