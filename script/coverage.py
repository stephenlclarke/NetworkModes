#!/usr/bin/env python3
"""Convert SwiftPM coverage to SonarQube generic coverage and enforce core coverage."""

from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    output = root / "coverage"
    output.mkdir(exist_ok=True)
    bin_path = Path(subprocess.check_output(["swift", "build", "--show-bin-path"], cwd=root, text=True).strip())
    candidates = list(bin_path.glob("*.xctest/Contents/MacOS/*"))
    candidates += list(bin_path.glob("*Tests.xctest")) + list(bin_path.glob("*Tests"))
    test_binaries = list({path.resolve() for path in candidates if path.is_file()})
    if len(test_binaries) != 1:
        sys.exit("Run swift test --enable-code-coverage before generating coverage.")
    report = subprocess.check_output([
        "xcrun", "llvm-cov", "export", "--format=lcov",
        f"--instr-profile={bin_path / 'codecov/default.profdata'}", str(test_binaries[0]),
    ], text=True)
    coverage = ET.Element("coverage", version="1")
    total = covered = 0
    for record in report.split("end_of_record"):
        entries = record.strip().splitlines()
        source_file = next((line[3:] for line in entries if line.startswith("SF:")), None)
        if source_file is None:
            continue
        path = Path(source_file)
        if "Sources/NetworkModesCore/" not in str(path):
            continue
        lines = {}
        for entry in entries:
            if entry.startswith("DA:"):
                number, count, *_ = entry[3:].split(",")
                lines[int(number)] = int(count) > 0
        file = ET.SubElement(coverage, "file", path=str(path.relative_to(root)))
        for number, hit in sorted(lines.items()):
            ET.SubElement(file, "lineToCover", lineNumber=str(number), covered=str(hit).lower())
        total += len(lines)
        covered += sum(lines.values())
    ET.ElementTree(coverage).write(root / "coverage.xml", encoding="utf-8", xml_declaration=True)
    percentage = covered * 100 / total if total else 0
    print(f"Core line coverage: {percentage:.1f}% ({covered}/{total})")
    if not total or percentage < 90:
        sys.exit("Core coverage must be at least 90%.")


if __name__ == "__main__":
    main()
