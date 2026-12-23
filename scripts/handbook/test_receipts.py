"""Synthetic F01 and X07 exercises. No production artifacts, services or release entries."""

import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

if __package__:
    from . import receipts as r
else:
    import receipts as r


ORIGINAL = b'{"items":[{"id":"demo","title":"First","related":[]}]}\n'


def sample():
    return dict(schema=1, fixture=True, product=r.PRODUCT, version="1.0.0", build="1",
                receipt="demo-a", channel="mock", rc="EXAMPLE", received_at="2026-12-20T12:00:00Z",
                commit="1" * 40, inputs_sha256="2" * 64, handbook_sha256=r.digest(ORIGINAL),
                artifacts={"archive": dict(ref="demo-archive", sha256="3" * 64),
                           "distribution": dict(ref="demo-store", sha256="4" * 64)})


class Custody(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.tmp = Path(temp.name).resolve()
        self.root = self.tmp / "receipts"
        self.meta = self.tmp / "receipt.json"
        self.book = self.tmp / "handbook.json"
        self.proof = self.tmp / "proof.json"
        self.manifest = sample()
        self.address = ("1.0.0", "1", "demo-a")
        self.book.write_bytes(ORIGINAL)

    def receive(self):
        self.meta.write_bytes(r.encode(self.manifest))
        return r.receive(self.root, self.meta, self.book)

    def write_event(self, report, **values):
        details = dict(**report["identity"], event_id="demo-release", kind="released",
                       recorded_at="2026-12-21T09:00:00Z", effective_at="2026-12-21T08:30:00Z",
                       seal_sha256=report["seal_sha256"], artifact="distribution",
                       artifact_sha256="4" * 64, regions=["CN"], evidence=dict(ref="demo", sha256="5" * 64))
        details.update(values)
        self.proof.write_bytes(r.encode(details))

    def event(self, report, **values):
        self.write_event(report, **values)
        return r.add_event(self.root, self.proof)

    def test_X07_receipt_removed_and_erratum(self):
        original = self.receive()
        self.assertFalse(original["released"])
        self.assertIn("events.released", original["missing"])
        release = self.event(original)
        self.assertTrue(release["has_release_evidence"])
        self.assertFalse(release["released"], "fixture must never count as released")
        with self.assertRaises(ValueError):
            self.event(original)
        # Simulate loss of the separate, disposable proof in this test's private tree.
        (self.root.joinpath("events", *self.address, "demo-release", "proof.json")).unlink()
        updated = self.event(original, event_id="demo-note-1", kind="correction", subject="demo-release",
                             recorded_at="2026-12-22T00:00:00Z", summary="补注演示，回执暂缺")
        self.assertEqual(updated["seal_sha256"], original["seal_sha256"])
        self.assertFalse(updated["released"] or updated["has_release_evidence"])
        self.assertIn("events.invalid.demo-release", updated["missing"])
        self.assertIn("events.released", updated["missing"])
        self.assertEqual(updated["events"][0]["recorded_at"], "2026-12-22T00:00:00Z")
        self.assertEqual(updated["events"][0]["summary"], "补注演示，回执暂缺")
        self.book.write_text('{"items":[]}')
        dest = self.tmp / "restored.json"
        self.assertEqual(r.restore(self.root, *self.address, dest).read_bytes(), ORIGINAL)
        with self.assertRaises(FileExistsError):
            r.restore(self.root, *self.address, dest)

    def test_X07_two_packages_one_build(self):
        original = self.receive()
        self.event(original)
        self.manifest["receipt"] = "demo-b"
        self.manifest["artifacts"]["archive"]["sha256"] = "6" * 64
        second = self.receive()
        first = r.verify(self.root, *self.address)
        self.assertEqual(first["conflicts"], [{"receipt": "demo-b", "fields": ["archive"]}])
        self.assertEqual(second["conflicts"], [{"receipt": "demo-a", "fields": ["archive"]}])
        self.assertFalse(first["released"])
        self.assertEqual(len(r.inventory(self.root)), 2)
        self.assertFalse(any(row["released"] for row in r.inventory(self.root)))
        with self.assertRaises(ValueError):
            self.event(second)
        self.assertEqual(original["seal_sha256"], first["seal_sha256"])
        self.assertNotEqual(first["seal_sha256"], second["seal_sha256"])

    def test_same_commit_different_sources(self):
        self.receive()
        self.manifest.update(receipt="demo-b", inputs_sha256="6" * 64)
        second = self.receive()
        self.assertEqual(second["conflicts"], [{"receipt": "demo-a", "fields": ["inputs_sha256"]}])

    def test_wrong_binary_build_seal_stage_or_proof(self):
        original = self.receive()
        for change in (dict(artifact_sha256="7" * 64), dict(build="2"), dict(seal_sha256="6" * 64),
                       dict(artifact="archive", artifact_sha256="3" * 64), dict(kind="unknown"),
                       dict(evidence=None), dict(kind="purchasable"), dict(regions=[])):
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.event(original, **change)
        self.assertEqual(r.verify(self.root, *self.address)["events"], [])
        approved = self.event(original, kind="approved")
        self.assertFalse(approved["has_release_evidence"])

    def test_missing_checks_are_not_passes(self):
        self.manifest["checks"] = {"T01": dict(status="pass")}
        with self.assertRaises(ValueError):
            self.receive()
        self.manifest["checks"] = {"T01": dict(status="untested")}
        report = self.receive()
        self.assertEqual(len([i for i in report["missing"] if i.startswith("checks.")]), 14)
        self.assertNotIn("checks.T01", report["missing"])
        with self.assertRaises(ValueError):
            self.receive()

    def test_bad_snapshot_no_overwrite_or_fallback(self):
        self.book.write_bytes(b'{"items":[]}')
        with self.assertRaises(ValueError):
            self.receive()
        self.book.write_bytes(ORIGINAL)
        self.receive()
        self.root.joinpath(*self.address, "handbook.json").write_bytes(b'{"items":[]}')
        with self.assertRaises(ValueError):
            r.verify(self.root, *self.address)
        dest = self.tmp / "missing.json"
        with self.assertRaises(ValueError):
            r.restore(self.root, *self.address, dest)
        self.assertFalse(dest.exists())

    def test_rejects_unsafe_inputs(self):
        for raw in (b'{"items":[],"items":[]}', b'{"version":"2.0","items":[]}',
                    b'{"items":[{"id":"a","title":"FAKE_PRIVATE_SAMPLE"}]}',
                    b'{"items":[{"id":"a","title":"A","visibility":"restricted"}]}',
                    b'{"items":[{"id":"a","title":"A"},{"id":"a","title":"B"}]}'):
            self.book.write_bytes(raw)
            self.manifest["handbook_sha256"] = r.digest(raw)
            with self.assertRaises(ValueError):
                self.receive()
        self.assertFalse(self.root.exists())
        self.book.write_bytes(ORIGINAL)
        self.manifest = sample()
        self.manifest.update(receipt="../outside")
        with self.assertRaises(ValueError):
            self.receive()
        self.manifest = sample()
        self.root.symlink_to(self.tmp, target_is_directory=True)
        with self.assertRaises(ValueError):
            self.receive()

    def test_read_only_cli(self):
        self.meta.write_bytes(r.encode(self.manifest))
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(r.main(["--root", str(self.root), "check", str(self.meta), str(self.book)]), 0)
        self.assertFalse(self.root.exists())
        expected = self.receive()
        with contextlib.redirect_stdout(io.StringIO()) as buffer:
            self.assertEqual(r.main(["--root", str(self.root), "verify", *self.address]), 0)
        self.assertEqual(json.loads(buffer.getvalue()), expected)

    def test_real_tree_rejects_fixtures(self):
        old = r.ROOT
        r.ROOT = self.root
        self.addCleanup(setattr, r, "ROOT", old)
        with self.assertRaises(ValueError):
            self.receive()
        self.assertFalse(self.root.exists())

    def test_read_verified_single_read_and_frozen_stale(self):
        frozen = r.encode(dict(json.loads(ORIGINAL), schema=2, stale=["demo"]))
        self.manifest.update(handbook_sha256=r.digest(frozen))
        self.book.write_bytes(frozen)
        original = self.receive()
        self.book.write_bytes(ORIGINAL)
        with patch.object(r, "read", wraps=r.read) as spy:
            raw, report = r.read_verified(self.root, *self.address)
        self.assertEqual(sum(call.args[0].name == "handbook.json" for call in spy.call_args_list), 1)
        self.assertEqual((raw, report), (frozen, original))
        self.assertEqual(report["handbook_sha256"], r.digest(raw))
        self.assertEqual(json.loads(raw)["stale"], ["demo"])
        with patch.object(r, "ROOT", self.root), self.assertRaises(ValueError):
            r.read_verified(self.root, *self.address)

    def test_metadata_permissions_and_timeline(self):
        for values in (dict(schema=True), dict(product="another.app"), dict(version="1.x"),
                       dict(build=1), dict(channel=""), dict(fixture="yes"),
                       dict(received_at="2026-12-20T00:00:00"), dict(received_at="not-a-date"),
                       dict(commit=""), dict(inputs_sha256="bad"),
                       dict(references={"source": dict(ref="../file", sha256="f" * 64)})):
            with self.subTest(values=values), self.assertRaises(ValueError):
                r.validate(dict(sample(), **values), ORIGINAL)
        for values in (dict(schema=99), dict(build="2"), dict(commit="a" * 40),
                       dict(visibility="restricted"), dict(receipt="demo-b"), dict(stale=["absent"]),
                       dict(stale=["demo", "demo"]), dict(items=[dict(id="demo", title="ok", schema=True)]),
                       dict(items=[dict(id="demo", title="ok", links=[dict(visibility="restricted")])])):
            raw = r.encode(dict(json.loads(ORIGINAL), **values))
            with self.subTest(values=values), self.assertRaises(ValueError):
                r.validate(dict(sample(), handbook_sha256=r.digest(raw)), raw)
        original = self.receive()
        for values in (dict(recorded_at="2026-12-19T09:00:00Z"), dict(effective_at="2026-12-24T09:00:00Z"),
                       dict(kind="correction", subject="../demo", summary="unsafe")):
            with self.subTest(values=values), self.assertRaises(ValueError):
                self.event(original, **values)
        with self.assertRaises(ValueError):
            r.restore(self.root, *self.address, self.root / "copy.json")
        with patch.object(r, "ROOT", self.tmp), self.assertRaises(ValueError):
            r.restore(self.root, *self.address, self.tmp / "copy.json")

    def cli(self, action, *args, expected=0):
        result = subprocess.run([sys.executable, "-B", r.__file__, "--root", self.root,
                                 action, *args], capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode, expected, result.stderr)
        out = json.loads(result.stdout) if result.stdout else {}
        if expected == 1:
            self.assertIn("Receipt rejected", result.stderr)
        summary = {k: out[k] for k in ("as_of", "fixture", "conflicts", "released", "restored") if k in out}
        if "events" in out:
            summary.update(receipt=out["identity"]["receipt"], events=[e["kind"] for e in out["events"]],
                           gaps=[m for m in out["missing"] if m.startswith("events.")])
        if "records" in out:
            summary["records"] = len(out["records"])
        print("X07 CLI", action, result.returncode, json.dumps(summary, sort_keys=True))
        return out

    def test_X07_cli_isolated_custody(self):
        self.meta.write_bytes(r.encode(self.manifest))
        self.assertEqual(self.cli("list")["records"], [])
        self.assertIn("checks.T01", self.cli("check", self.meta, self.book)["missing"])
        self.assertFalse(self.root.exists())
        initial = self.cli("receive", self.meta, self.book)
        self.assertTrue(initial["fixture"])
        self.cli("receive", self.meta, self.book, expected=1)
        self.cli("verify", *self.address, "--as-of", "2026-12-19T00:00:00Z", expected=1)
        self.write_event(initial)
        release = self.cli("event", self.proof)
        self.assertTrue(release["has_release_evidence"])
        self.assertFalse(release["released"])
        self.write_event(initial, kind="correction", event_id="note", recorded_at="2026-12-22T00:00:00Z",
                         subject="demo-release", summary="演练补注")
        correction = self.cli("event", self.proof)
        self.assertEqual(correction["events"][1]["summary"], "演练补注")
        before = self.cli("verify", *self.address, "--as-of", "2026-12-21T16:59:59+08:00")
        self.assertEqual(before["events"], [])
        at = self.cli("verify", *self.address, "--as-of", "2026-12-21T09:00:00Z")
        self.assertEqual(at["events"], release["events"])
        self.manifest.update(receipt="demo-b", received_at="2026-12-23T00:00:00Z")
        self.manifest["artifacts"]["distribution"]["sha256"] = "9" * 64
        self.meta.write_bytes(r.encode(self.manifest))
        other = self.cli("receive", self.meta, self.book, expected=2)
        self.assertEqual(other["conflicts"], [{"receipt": "demo-a", "fields": ["distribution"]}])
        self.assertEqual(len(self.cli("list", expected=2)["records"]), 2)
        prior = self.cli("verify", *self.address, "--as-of", "2026-12-22T00:00:00Z")
        self.assertFalse(prior["conflicts"])
        self.assertEqual(prior["events"], correction["events"])
        # Only discard the synthetic proof in this temporary directory.
        self.root.joinpath("events", *self.address, "demo-release", "proof.json").unlink()
        damaged = self.cli("verify", *self.address, expected=2)
        self.assertIn("events.invalid.demo-release", damaged["missing"])
        self.assertIn("events.released", damaged["missing"])
        self.assertFalse(damaged["released"] or damaged["has_release_evidence"])
        self.assertEqual(damaged["seal_sha256"], initial["seal_sha256"])
        self.book.write_bytes(b'{"items":[]}')
        dest = self.tmp / "restored.json"
        self.assertTrue(self.cli("restore", *self.address, dest)["restored"])
        self.assertEqual(dest.read_bytes(), ORIGINAL)
        self.cli("restore", *self.address, dest, expected=1)


if __name__ == "__main__":
    unittest.main()
