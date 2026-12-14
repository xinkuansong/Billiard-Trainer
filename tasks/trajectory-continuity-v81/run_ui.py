"""Run the v81 native gestures and retain their screen recording under a fleet lease."""
import argparse
import signal
import subprocess
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--udid", required=True)
    parser.add_argument("--derived-data", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--rapid", action="store_true")
    args = parser.parse_args()
    output = Path(args.output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    subprocess.run(["xcrun", "simctl", "boot", args.udid], check=True)
    subprocess.run(["xcrun", "simctl", "bootstatus", args.udid, "-b"], check=True)
    with (output / "recording.log").open("w") as recording_log:
        recording = subprocess.Popen([
            "xcrun", "simctl", "io", args.udid, "recordVideo", "--codec=h264",
            str(output / "continuous-preview.mp4")
        ], stdout=recording_log, stderr=subprocess.STDOUT)
        try:
            with (output / "make.log").open("w") as test_log:
                result = subprocess.run([
                    "make", "-f", "scripts/Makefile", "_test",
                    "DERIVED_DATA=" + args.derived_data,
                    "TEST_DESTINATION=platform=iOS Simulator,id=" + args.udid,
                    "TEST_LOG=" + str(output / "test.log"),
                    "TEST_JUNIT=" + str(output / "tests.xml"),
                    "TEST_RESULT_BUNDLE=" + str(output / "tests.xcresult"),
                    "ONLY_TESTING=CuePhysUITests/AngleDynamicAssistUITests/" + ("testV81DailyFastReversePreview" if args.rapid else "testV81DailyContinuousPreview"),
                    "TEST_BUILD_SETTINGS=-collect-test-diagnostics never" + ("" if args.rapid else " -only-testing:CuePhysUITests/AngleDynamicAssistUITests/testV81ComposerContinuousPreview")
                ], stdout=test_log, stderr=subprocess.STDOUT)
        finally:
            recording.send_signal(signal.SIGINT)
            recording.wait(timeout=30)
            subprocess.run(["xcrun", "simctl", "shutdown", args.udid], check=True)
    raise SystemExit(result.returncode)


if __name__ == "__main__":
    main()
