"""Tests of scripts/regression.py. They run before every regression (preflight) and alone with
`python3 -m unittest discover -s scripts/tests`."""
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
_SPEC = importlib.util.spec_from_file_location("regression", Path(__file__).resolve().parent.parent / "regression.py")
regression = importlib.util.module_from_spec(_SPEC)
sys.modules["regression"] = regression
_SPEC.loader.exec_module(regression)


def case(name, result="Passed", seconds=1.0, failure=None):
    node = {"nodeType": "Test Case", "name": name, "result": result, "durationInSeconds": seconds}
    if failure:
        node["children"] = [{"nodeType": "Failure Message", "name": failure}]
    return node


SAMPLE = {"testNodes": [{"nodeType": "Test Plan", "name": "OndeAnotar", "children": [
    {"nodeType": "UI test bundle", "name": "OndeAnotarUITests", "children": [
        {"nodeType": "Test Suite", "name": "AlertsE2ETests",
         "nodeIdentifierURL": "test://com.apple.xcode/OndeAnotar/OndeAnotarUITests/AlertsE2ETests",
         "children": [
             case("testBirthday()", "Failed", 5.2,
                  "AlertsE2ETests.swift:15: XCTAssertTrue failed - Fernanda deveria estar no aviso"),
             case("testSettings()", "Passed", 13.4),
         ]},
    ]},
    {"nodeType": "Unit test bundle", "name": "OndeAnotarTests", "children": [
        {"nodeType": "Test Suite", "name": "iCloud sync",
         "nodeIdentifierURL": "test://com.apple.xcode/OndeAnotar/OndeAnotarTests/CloudSyncTests",
         "children": [case("offByDefault()", seconds=0.01), case("statusMessages()", "Skipped", 0)]},
    ]},
]}]}


class ParseTests(unittest.TestCase):
    def test_suites_cases_and_failures(self):
        suites = regression.parse_tests(SAMPLE)
        self.assertEqual([(s.bundle, s.identifier, s.title) for s in suites], [
            ("OndeAnotarUITests", "AlertsE2ETests", "Alertas e Ajustes"),
            ("OndeAnotarTests", "CloudSyncTests", "iCloud sync"),
        ])
        alerts = suites[0]
        self.assertEqual((alerts.count("Passed"), alerts.count("Failed")), (1, 1))
        failure = alerts.cases[0].failures[0]
        self.assertEqual((failure.file, failure.line, failure.message),
                         ("AlertsE2ETests.swift", 15, "Fernanda deveria estar no aviso"))

    def test_clean_message_keeps_the_sentence_the_test_wrote(self):
        self.assertEqual(regression.clean_message("XCTAssertTrue failed - Aviso não apareceu"), "Aviso não apareceu")
        self.assertEqual(regression.clean_message('XCTAssertEqual failed: ("1") is not equal to ("0") - Começa desligado'),
                         'Começa desligado (("1") is not equal to ("0"))')
        self.assertEqual(regression.clean_message("Expectation failed: (count → 2) == 3"), "Expectation failed: (count → 2) == 3")

    def test_report_lists_the_failure_with_its_reason(self):
        text = regression.report(regression.parse_tests(SAMPLE))
        self.assertIn("✗ Alertas e Ajustes  1/2", text)
        self.assertIn("Fernanda deveria estar no aviso", text)
        self.assertIn("(pulado)", text)


class ValidateTests(unittest.TestCase):
    def suites(self, *results):
        suites = [regression.Suite("OndeAnotarUITests", "A", "A"), regression.Suite("OndeAnotarTests", "B", "B")]
        for index, result in enumerate(results):
            suites[index % 2].cases.append(regression.Case(f"t{index}", result))
        return suites

    def test_a_clean_full_run_passes(self):
        self.assertEqual(regression.validate(self.suites("Passed", "Passed"), 0, True, 2), [])

    def test_failures_and_skips_fail(self):
        problems = regression.validate(self.suites("Failed", "Skipped"), 65, True, None)
        self.assertTrue(any("falharam" in p for p in problems))
        self.assertTrue(any("pulados" in p for p in problems))

    def test_fewer_tests_than_last_pass_needs_permission(self):
        self.assertTrue(any("menos" in p for p in regression.validate(self.suites("Passed", "Passed"), 0, True, 3)))
        self.assertEqual(regression.validate(self.suites("Passed", "Passed"), 0, True, 3, allow_fewer=True), [])

    def test_a_missing_bundle_fails_a_full_run_only(self):
        only_ui = [regression.Suite("OndeAnotarUITests", "A", "A", [regression.Case("t", "Passed")])]
        self.assertTrue(any("Testes de unidade" in p for p in regression.validate(only_ui, 0, True, None)))
        self.assertEqual(regression.validate(only_ui, 0, False, None), [])

    def test_a_build_failure_without_failed_tests_fails(self):
        self.assertTrue(any("compilou" in p for p in regression.validate([], 65, True, None)))


class RecordAndSelectionTests(unittest.TestCase):
    def test_record_round_trip_and_old_format(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "regression-passed"
            regression.write_record(path, "abc123", 103)
            record = regression.read_record(path)
            self.assertEqual((record.tree, record.tests), ("abc123", 103))
            path.write_text("def456\n")  # written by the old regression.sh
            record = regression.read_record(path)
            self.assertEqual((record.tree, record.tests), ("def456", None))
            self.assertEqual(regression.read_record(Path(folder) / "missing").tree, None)

    def test_only_matches_portuguese_titles_and_class_names(self):
        groups = [("OndeAnotarUITests", "AlertsE2ETests", "Alertas e Ajustes"),
                  ("OndeAnotarTests", "CloudSyncTests", "iCloud sync")]
        self.assertEqual(regression.resolve_only(["alertas"], groups), ["-only-testing:OndeAnotarUITests/AlertsE2ETests"])
        self.assertEqual(regression.resolve_only(["CloudSync", "OndeAnotarTests/X"], groups),
                         ["-only-testing:OndeAnotarTests/CloudSyncTests", "-only-testing:OndeAnotarTests/X"])
        with self.assertRaises(ValueError):
            regression.resolve_only(["nada"], groups)

    def test_catalog_finds_the_real_test_groups(self):
        identifiers = {identifier for _, identifier, _ in regression.catalog()}
        self.assertTrue({"AlertsE2ETests", "ClientsE2ETests", "DataSafetyTests", "CloudSyncTests"} <= identifiers)

    def test_cloudkit_link_is_found_in_the_project(self):
        flags = 'OTHER_LDFLAGS = (\n\t"$(inherited)",\n\t"-framework",\n\tCloudKit,\n);'
        self.assertEqual(regression.cloudkit_links(flags + "\n" + flags), 2)
        self.assertEqual(regression.cloudkit_links('OTHER_LDFLAGS = (\n\t"$(inherited)",\n);'), 0)
        project = (regression.ROOT / regression.PROJECT / "project.pbxproj").read_text()
        self.assertEqual(regression.cloudkit_links(project), 2)

    def test_durations(self):
        self.assertEqual(regression.duration(0.2), "<1s")
        self.assertEqual(regression.duration(9.6), "10s")
        self.assertEqual(regression.duration(245), "4min 05s")


if __name__ == "__main__":
    unittest.main()
