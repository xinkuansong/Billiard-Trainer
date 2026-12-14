"""Verify the frozen steady-opacity build while holding one simulator lease."""
import argparse
import json
from pathlib import Path
import signal
import subprocess


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--udid", required=True)
    parser.add_argument("--receipt", required=True)
    parser.add_argument("--prefix", default="steady")
    parser.add_argument("--rebuild", action="store_true")
    parser.add_argument("--minimal", action="store_true")
    args = parser.parse_args()
    receipt = json.loads(Path(args.receipt).read_text())
    source = Path(receipt["source"])
    work = Path(receipt["work"])
    evidence = Path(receipt["evidence"])
    runs = list((work / "SimDerivedData/Build/Products").glob("*.xctestrun"))
    assert len(runs) == 1, runs

    def run_tests(name, selectors, rebuild=False):
        command = [
            "make", "-f", str(source / "scripts/Makefile"), "_test",
            "TEST_ACTION=" + ("test" if rebuild else "test-without-building"),
            "DERIVED_DATA=" + str(work / "SimDerivedData"),
            "TEST_DESTINATION=platform=iOS Simulator,id=" + args.udid,
            "TEST_CODE_COVERAGE=NO", "TEST_LOG=" + str(evidence / (name + ".log")),
            "TEST_JUNIT=" + str(evidence / (name + ".xml")),
            "TEST_RESULT_BUNDLE=" + str(evidence / (name + ".xcresult")),
            "TEST_BUILD_SETTINGS=-jobs 4 -collect-test-diagnostics never "
            + " ".join("-only-testing:" + selector for selector in selectors),
        ]
        if not rebuild:
            command.append("TEST_XCTESTRUN=" + str(runs[0]))
        (evidence / (name + "-command.json")).write_text(json.dumps(command, indent=2))
        with (evidence / (name + "-wrapper.log")).open("w") as log:
            return subprocess.run(command, cwd=source, stdout=log, stderr=subprocess.STDOUT).returncode

    # Own the boot state and shut down before returning the shared lease.
    subprocess.run(["xcrun", "simctl", "boot", args.udid], check=True)
    subprocess.run(["xcrun", "simctl", "bootstatus", args.udid, "-b"], check=True)
    try:
        status = run_tests(args.prefix + "-unit", [
            "CuePhysTests/ContinuousTrajectoryPreviewTests",
            "CuePhysTests/Daily3DTrajectoryVisibilityTests",
            "CuePhysTests/IdealDirectionIntegrationTests",
        ], rebuild=args.rebuild)
        if status:
            return status
        with (evidence / (args.prefix + "-recording.log")).open("w") as log:
            recording = subprocess.Popen([
                "xcrun", "simctl", "io", args.udid, "recordVideo", "--codec=h264",
                str(evidence / (args.prefix + "-native.mp4")),
            ], stdout=log, stderr=subprocess.STDOUT)
            try:
                return run_tests(args.prefix + "-ui", [
                    "CuePhysUITests/AngleDynamicAssistUITests/testV81DailyFastReversePreview",
                ] + (["CuePhysUITests/AngleDynamicAssistUITests/testV81DailyFullTrajectoryContinuity"] if args.minimal else []))
            finally:
                recording.send_signal(signal.SIGINT)
                recording.wait(timeout=30)
    finally:
        subprocess.run(["xcrun", "simctl", "shutdown", args.udid], check=True)


if __name__ == "__main__":
    raise SystemExit(main())
