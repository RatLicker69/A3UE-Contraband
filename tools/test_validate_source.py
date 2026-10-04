#!/usr/bin/env python3
"""Exercise the static validator with broken configuration and registration fixtures."""

from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


class ValidatorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="ctb-validator-")
        cls.root = Path(cls.directory.name) / "repo"
        shutil.copytree(Path(__file__).resolve().parents[1], cls.root,
                        ignore=shutil.ignore_patterns(".git", ".hemttout", "__pycache__", ".venv"))

    @classmethod
    def tearDownClass(cls):
        cls.directory.cleanup()

    def run_validator(self):
        return subprocess.run([sys.executable, "tools/validate_source.py"], cwd=self.root,
                              text=True, capture_output=True, check=False)

    def reject(self, file, before, after, diagnostic):
        path = self.root / file
        source = path.read_text(encoding="utf-8")
        self.assertIn(before, source)
        try:
            path.write_text(source.replace(before, after, 1), encoding="utf-8")
            result = self.run_validator()
            self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
            self.assertIn(diagnostic, result.stdout)
        finally:
            path.write_text(source, encoding="utf-8")

    def test_current_source(self):
        result = self.run_validator()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_configuration_boundaries(self):
        cases = [
            ("maximumDetourMultiplier = 1.6;", "maximumDetourMultiplier = 1;", "Relay detour bound"),
            ("tick = 5;", "tick = 0;", "effect tick/stamina"),
            ("aimCoef = 0.72;", "aimCoef = -1;", "effect coefficients"),
            ("personalPrice = 90;", "personalPrice = -90;", "personal/faction prices"),
            ("effectDuration = 480;", "effectDuration = 0;", "effect durations"),
            ("crateMinimum = 1;", "crateMinimum = 0;", "crate range"),
            ("preferredWeights[] = {5, 3};", "preferredWeights[] = {5};", "categories/weights"),
        ]
        for before, after, diagnostic in cases:
            with self.subTest(diagnostic=diagnostic):
                self.reject("addons/main/CfgContraband.hpp", before, after, diagnostic)

    def test_remote_policy(self):
        self.reject("addons/main/CfgRemoteExec.hpp", "allowedTargets = REMOTE_TARGET_SERVER;",
                    "allowedTargets = REMOTE_TARGET_ANY;", "request remote target/JIP policy")

    def test_authority_guard(self):
        self.reject("addons/main/functions/fnc_acceptOffer.sqf",
                    "!isServer || {isRemoteExecuted}", "!isServer", "campaign mutation lacks local-server guard")

    def test_registration(self):
        self.reject("addons/main/XEH_PREP.hpp", "PREP(authorizeDrug);\n", "", "XEH_PREP doesn't exactly match")

    def test_symbol_resolution(self):
        self.reject("addons/main/functions/fnc_handleRequest.sqf", "FUNC(authorizeDrug)",
                    "FUNC(missingDrugHandler)", "unresolved function missingDrugHandler")
        self.reject("addons/main/functions/fnc_authorizeDrug.sqf", "LLSTRING(CantUseAnother)",
                    "LLSTRING(MissingDrugMessage)", "unresolved localized string MissingDrugMessage")

    def test_hals_price(self):
        self.reject("addons/main/CfgHALsAddons.hpp", "price = 90;", "price = 91;", "HALs price differs")


if __name__ == "__main__":
    unittest.main()
