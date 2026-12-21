#!/usr/bin/env python3
"""Regression gate for Onde Anotar: runs and validates every unit and E2E test.

Called by .githooks/pre-push, scripts/release.sh and the GitHub CI, never on commit
(the user's rule). Standard library only; works with the Python 3.9 that ships with macOS.

Usage (from anywhere in the repository):
  scripts/regression.py                 run everything
  scripts/regression.py --if-needed     skip when this exact code already passed (hooks, release)
  scripts/regression.py --only Alertas  run one group while fixing something (never recorded)
  scripts/regression.py --list          groups that --only accepts
  scripts/regression.py --ci            GitHub CI: ad-hoc signing, annotations, step summary
  scripts/regression.py -- ARGS         extra xcodebuild arguments

It runs once per version of the code: after a full pass, the tested tree and the number
of tests are recorded in .git/regression-passed. Besides "no test failed", it validates
that no test was skipped, that both test bundles ran, that the number of tests did not go
down since the last pass (a removed test needs the user's OK: --allow-fewer), and that the
Debug entitlements carry nothing that would keep the CI and the tests from launching the app.
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import argparse  # noqa: E402
import io  # noqa: E402
import json  # noqa: E402
import os  # noqa: E402
import re  # noqa: E402
import shutil  # noqa: E402
import subprocess  # noqa: E402
import time  # noqa: E402
import unittest  # noqa: E402
from dataclasses import dataclass, field  # noqa: E402
from pathlib import Path  # noqa: E402
from typing import Optional  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
PROJECT = "OndeAnotar.xcodeproj"
SCHEME = "OndeAnotar"
BUILD = ROOT / "build"
RESULT = BUILD / "regression.xcresult"
LOG = BUILD / "regression.log"
UNIT = "OndeAnotarTests"
UI = "OndeAnotarUITests"
DEBUG_ENTITLEMENTS = ROOT / "OndeAnotar.entitlements"
CI_SIGNING = ["CODE_SIGN_IDENTITY=-", "CODE_SIGN_STYLE=Manual", "DEVELOPMENT_TEAM="]

BUNDLE_TITLES = {UI: "Testes de tela (E2E)", UNIT: "Testes de unidade"}
# Screens tested by each E2E class, in Portuguese for the report and for --only.
SUITE_TITLES = {
    "AlertsE2ETests": "Alertas e Ajustes",
    "AppearanceE2ETests": "Aparência",
    "ClientsE2ETests": "Clientes",
    "ProspectsE2ETests": "Paquerinhas",
}


# MARK: - Results


@dataclass
class Failure:
    message: str
    file: Optional[str] = None
    line: Optional[int] = None


@dataclass
class Case:
    name: str
    result: str
    seconds: float = 0.0
    failures: list = field(default_factory=list)


@dataclass
class Suite:
    bundle: str
    identifier: str
    title: str
    cases: list = field(default_factory=list)

    def count(self, result: str) -> int:
        return sum(1 for c in self.cases if c.result == result)

    @property
    def seconds(self) -> float:
        return sum(c.seconds for c in self.cases)


FAILURE_LOCATION = re.compile(r"^(?P<file>[^:\s]+\.swift):(?P<line>\d+):\s*(?P<message>.*)$", re.S)
XCT_PREFIX = re.compile(r"^XCT\w+ failed(?::\s*(?P<detail>.*?))?(?:\s+-\s+(?P<human>.*))?$", re.S)


def clean_message(text: str) -> str:
    """Keeps the sentence the test wrote ("Fernanda deveria estar no aviso"), not the XCTest prefix."""
    text = text.strip()
    match = XCT_PREFIX.match(text)
    if not match:
        return text
    human, detail = (match.group("human") or "").strip(), (match.group("detail") or "").strip()
    if human and detail:
        return f"{human} ({detail})"
    return human or detail or text


def parse_failure(text: str) -> Failure:
    match = FAILURE_LOCATION.match(text.strip())
    if match:
        return Failure(clean_message(match.group("message")), match.group("file"), int(match.group("line")))
    return Failure(clean_message(text))


def parse_tests(data: dict) -> list:
    """Suites and test cases from `xcresulttool get test-results tests`."""
    suites = []

    def visit(node: dict, bundle: Optional[str]) -> None:
        kind = node.get("nodeType")
        if kind in ("Unit test bundle", "UI test bundle"):
            bundle = node.get("name")
        if kind == "Test Suite":
            identifier = node.get("nodeIdentifierURL", "").rstrip("/").rsplit("/", 1)[-1] or node.get("name", "?")
            title = SUITE_TITLES.get(identifier, node.get("name", identifier))
            suite = Suite(bundle or "?", identifier, title)
            for child in node.get("children") or []:
                if child.get("nodeType") == "Test Case":
                    suite.cases.append(parse_case(child))
                else:
                    visit(child, bundle)
            if suite.cases:
                suites.append(suite)
            return
        for child in node.get("children") or []:
            visit(child, bundle)

    for node in data.get("testNodes") or []:
        visit(node, None)
    return suites


def parse_case(node: dict) -> Case:
    failures = []

    def collect(n: dict) -> None:
        for child in n.get("children") or []:
            if child.get("nodeType") == "Failure Message":
                failures.append(parse_failure(child.get("name", "")))
            collect(child)

    collect(node)
    return Case(node.get("name", "?"), node.get("result", "?"), float(node.get("durationInSeconds") or 0), failures)


# MARK: - Validation


@dataclass
class Record:
    tree: Optional[str] = None
    tests: Optional[int] = None


def read_record(path: Path) -> Record:
    """The last full pass. Accepts the old format of regression.sh (just the tree)."""
    try:
        text = path.read_text().strip()
    except OSError:
        return Record()
    try:
        data = json.loads(text)
        if isinstance(data, dict):
            return Record(data.get("tree"), data.get("tests"))
    except ValueError:
        pass
    return Record(text or None, None)


def write_record(path: Path, tree: str, tests: int) -> None:
    path.write_text(json.dumps({"tree": tree, "tests": tests, "date": time.strftime("%Y-%m-%d %H:%M")}) + "\n")


def validate(suites: list, xcodebuild_status: int, full_run: bool, previous: Optional[int],
             allow_fewer: bool = False) -> list:
    """Every reason the run is not a pass, in Portuguese. Empty means it passed."""
    problems = []
    cases = [c for s in suites for c in s.cases]
    failed = [c for c in cases if c.result == "Failed"]
    skipped = [c for c in cases if c.result == "Skipped"]
    if failed:
        problems.append(f"{len(failed)} teste(s) falharam.")
    if xcodebuild_status != 0 and not failed:
        problems.append("O xcodebuild falhou sem nenhum teste falhar: provavelmente não compilou ou o app não abriu.")
    if not cases:
        problems.append("Nenhum teste rodou.")
    if full_run:
        for bundle, title in BUNDLE_TITLES.items():
            if not any(s.bundle == bundle for s in suites):
                problems.append(f"{title}: nenhum teste rodou ({bundle}).")
        if skipped:
            problems.append(f"{len(skipped)} teste(s) pulados: a regressão não aceita testes pulados.")
        if previous is not None and len(cases) < previous and not allow_fewer:
            problems.append(f"Rodaram {len(cases)} testes, menos que os {previous} da última vez que passou. "
                            "Algum teste foi removido? Só com autorização do usuário: --allow-fewer.")
    return problems


def cloudkit_links(project: str) -> int:
    """How many build configurations link CloudKit.framework (OTHER_LDFLAGS = (... "-framework", CloudKit, ...);)."""
    flags = re.findall(r"OTHER_LDFLAGS = \((.*?)\);", project, re.S)
    return sum(1 for f in flags if re.search(r'"-framework",\s*CloudKit,', f))


def preflight() -> list:
    """Checks that need no build."""
    problems = []
    if not shutil.which("xcodebuild"):
        problems.append("xcodebuild não encontrado: instale o Xcode.")
    try:
        if "com.apple.developer." in DEBUG_ENTITLEMENTS.read_text():
            problems.append(f"{DEBUG_ENTITLEMENTS.name} (Debug) tem permissões que exigem perfil da Apple "
                            "(iCloud, push…): o CI e os testes assinam sem perfil e o app não abriria. "
                            "Elas ficam só em OndeAnotar-iCloud.entitlements (Release).")
    except OSError:
        problems.append(f"{DEBUG_ENTITLEMENTS.name} não encontrado.")
    try:
        project = (ROOT / PROJECT / "project.pbxproj").read_text()
        if cloudkit_links(project) < 2:
            problems.append("O app precisa ligar o CloudKit (OTHER_LDFLAGS -framework CloudKit, Debug e Release): "
                            "sem isso o isolamento do macOS bloqueia o iCloud.")
    except OSError:
        problems.append(f"{PROJECT} não encontrado.")
    output = io.StringIO()
    tests = unittest.defaultTestLoader.discover(str(ROOT / "scripts" / "tests"), top_level_dir=str(ROOT / "scripts" / "tests"))
    if not unittest.TextTestRunner(stream=output, verbosity=0).run(tests).wasSuccessful():
        problems.append("Os testes do próprio script (scripts/tests) falharam:\n" + output.getvalue())
    return problems


# MARK: - Choosing tests


def catalog() -> list:
    """(bundle, identifier, title) of every test group, read from the test sources."""
    groups = []
    for path in sorted((ROOT / UI).glob("*.swift")):
        for match in re.finditer(r"class\s+(\w+)\s*:\s*XCTestCase", path.read_text()):
            groups.append((UI, match.group(1), SUITE_TITLES.get(match.group(1), match.group(1))))
    suite = re.compile(r'@Suite\((?:"([^"]*)")?[^\n]*\)\s*(?:@\w+\s*)*struct\s+(\w+)')
    for path in sorted((ROOT / UNIT).glob("*.swift")):
        for match in suite.finditer(path.read_text()):
            groups.append((UNIT, match.group(2), match.group(1) or match.group(2)))
    return groups


def resolve_only(names: list, groups: list) -> list:
    """`-only-testing:` arguments for --only. Raises ValueError for a name that matches nothing."""
    selected = []
    for name in names:
        if "/" in name:
            selected.append(name)
            continue
        key = name.casefold()
        matches = [f"{b}/{i}" for b, i, t in groups if key in i.casefold() or key in t.casefold()]
        if not matches:
            raise ValueError(name)
        selected.extend(matches)
    return [f"-only-testing:{s}" for s in dict.fromkeys(selected)]


# MARK: - Running


def git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def tested_tree() -> Optional[str]:
    """Tree of the code on disk, or None when there are unstaged or untracked files
    (then what is tested is not a tree git knows, and nothing is recorded or skipped)."""
    if git("diff", "--quiet").returncode != 0:
        return None
    if git("ls-files", "--others", "--exclude-standard").stdout.strip():
        return None
    tree = git("write-tree")
    return tree.stdout.strip() if tree.returncode == 0 else None


def record_path() -> Path:
    git_dir = git("rev-parse", "--git-dir").stdout.strip() or ".git"
    return (ROOT / git_dir).resolve() / "regression-passed"


TEST_DONE = re.compile(r"^(?:Test Case '.*' (passed|failed)|[✔✘] Test .* (passed|failed) after)")


def run_xcodebuild(extra: list, live: bool) -> int:
    BUILD.mkdir(exist_ok=True)
    shutil.rmtree(RESULT, ignore_errors=True)
    command = ["xcodebuild", "-project", PROJECT, "-scheme", SCHEME, "-destination", "platform=macOS",
               "-resultBundlePath", str(RESULT), *extra, "test"]
    done = failed = 0
    started = time.time()
    with LOG.open("w", encoding="utf-8") as log:
        log.write("$ " + " ".join(command) + "\n")
        process = subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   text=True, encoding="utf-8", errors="replace", bufsize=1)
        assert process.stdout is not None
        for line in process.stdout:
            log.write(line)
            match = TEST_DONE.match(line)
            if match:
                done += 1
                failed += (match.group(1) or match.group(2)) == "failed"
            if live:
                phase = f"{done} testes concluídos" + (f", {failed} falharam" if failed else "") if done else "compilando"
                sys.stdout.write(f"\r  … {phase} · {duration(time.time() - started)}   ")
                sys.stdout.flush()
        status = process.wait()
    if live:
        sys.stdout.write("\r" + " " * 60 + "\r")
    return status


def read_results() -> list:
    output = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "tests", "--path", str(RESULT), "--compact"],
                            capture_output=True, text=True)
    if output.returncode != 0:
        return []
    try:
        return parse_tests(json.loads(output.stdout))
    except ValueError:
        return []


# MARK: - Report


def duration(seconds: float) -> str:
    if seconds < 1:
        return "<1s"
    minutes, rest = divmod(int(round(seconds)), 60)
    return f"{minutes}min {rest:02d}s" if minutes else f"{rest}s"


def source_path(file: Optional[str]) -> Optional[str]:
    if not file:
        return None
    for folder in (UI, UNIT):
        candidate = ROOT / folder / Path(file).name
        if candidate.exists():
            return str(candidate.relative_to(ROOT))
    return file


def report(suites: list) -> str:
    lines = []
    for bundle, title in BUNDLE_TITLES.items():
        group = [s for s in suites if s.bundle == bundle]
        if not group:
            continue
        lines.append(f"  {title}")
        width = max(len(s.title) for s in group)
        for suite in sorted(group, key=lambda s: (s.count("Failed") == 0, s.title.casefold())):
            ok = suite.count("Failed") == 0
            total = len(suite.cases)
            lines.append(f"    {'✓' if ok else '✗'} {suite.title.ljust(width)}  {suite.count('Passed')}/{total}"
                         f"  {duration(suite.seconds)}")
            for case in suite.cases:
                if case.result == "Failed":
                    lines.append(f"        ✗ {case.name}")
                    for failure in case.failures or [Failure("sem mensagem")]:
                        where = f"{source_path(failure.file)}:{failure.line} — " if failure.file else ""
                        lines.append(f"          {where}{failure.message}")
                elif case.result == "Skipped":
                    lines.append(f"        – {case.name} (pulado)")
    return "\n".join(lines)


def totals(suites: list) -> str:
    cases = [c for s in suites for c in s.cases]
    count = lambda result: sum(1 for c in cases if c.result == result)  # noqa: E731
    return (f"  {len(cases)} testes · {count('Passed')} passaram · {count('Failed')} falharam · "
            f"{count('Skipped')} pulados")


def github_annotations(suites: list) -> None:
    for suite in suites:
        for case in suite.cases:
            for failure in case.failures:
                path = source_path(failure.file)
                where = f" file={path},line={failure.line}" if path else ""
                print(f"::error{where}::{suite.title} · {case.name}: {failure.message}".replace("\n", " "))


def github_summary(suites: list, problems: list) -> None:
    target = os.environ.get("GITHUB_STEP_SUMMARY")
    if not target:
        return
    rows = ["| | Grupo | Passaram | Tempo |", "|---|---|---|---|"]
    for suite in suites:
        rows.append(f"| {'✅' if suite.count('Failed') == 0 else '❌'} | {BUNDLE_TITLES.get(suite.bundle, suite.bundle)} · "
                    f"{suite.title} | {suite.count('Passed')}/{len(suite.cases)} | {duration(suite.seconds)} |")
    head = "## ✅ Regressão passou" if not problems else "## ❌ Regressão falhou\n\n" + "\n".join(f"- {p}" for p in problems)
    with open(target, "a", encoding="utf-8") as summary:
        summary.write(f"{head}\n\n{totals(suites).strip()}\n\n" + "\n".join(rows) + "\n")


def log_errors() -> str:
    try:
        lines = LOG.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return ""
    errors = [line for line in lines if re.search(r"error:|\*\* .*FAILED \*\*", line)]
    return "\n".join(f"    {line.strip()}" for line in errors[-15:])


# MARK: - Main


def main(argv: list, xcodebuild_extra: Optional[list] = None) -> int:
    parser = argparse.ArgumentParser(description="Roda e valida todos os testes de unidade e de tela.")
    parser.add_argument("--if-needed", action="store_true", help="pula se este código exato já passou")
    parser.add_argument("--only", action="append", default=[], metavar="GRUPO",
                        help="roda só um grupo (nome em português, classe ou Alvo/Classe); nunca grava como aprovado")
    parser.add_argument("--list", action="store_true", help="lista os grupos que --only aceita")
    parser.add_argument("--ci", action="store_true", help="CI do GitHub: assinatura ad-hoc, anotações e resumo")
    parser.add_argument("--allow-fewer", action="store_true",
                        help="aceita menos testes que da última vez (só com autorização do usuário)")
    parser.epilog = "Argumentos depois de -- vão direto para o xcodebuild."
    args = parser.parse_args(argv)
    os.chdir(ROOT)

    if args.list:
        for bundle, identifier, title in catalog():
            print(f"  {BUNDLE_TITLES[bundle]:<22} {title}  ({identifier})")
        return 0

    problems = preflight()
    if problems:
        print("✗ Regressão não começou:")
        print("\n".join(f"  • {p}" for p in problems))
        return 1

    full_run = not args.only
    record = record_path()
    previous = read_record(record) if full_run and not args.ci else Record()
    tree_before = tested_tree() if full_run and not args.ci else None
    if args.if_needed and tree_before and previous.tree == tree_before:
        print("✓ Regressão já passou com este código; não precisa rodar de novo.")
        return 0

    extra = list(xcodebuild_extra or [])
    if args.ci:
        extra += CI_SIGNING
    if args.only:
        try:
            extra += resolve_only(args.only, catalog())
        except ValueError as unknown:
            print(f"✗ Nenhum grupo de testes com \"{unknown}\". Grupos: scripts/regression.py --list")
            return 2

    scope = "só " + ", ".join(args.only) if args.only else "testes de unidade + de tela"
    print(f"▶︎ Regressão · {scope} (o app vai abrir algumas vezes; não mexa no mouse)…")
    started = time.time()
    status = run_xcodebuild(extra, live=sys.stdout.isatty() and not args.ci)
    suites = read_results()

    if suites:
        print(report(suites))
    print(f"{totals(suites)} · {duration(time.time() - started)}")
    problems = validate(suites, status, full_run, previous.tests, args.allow_fewer)
    if args.ci:
        github_annotations(suites)
        github_summary(suites, problems)

    if problems:
        print("✗ Regressão falhou. Nada de push ou TestFlight até passar.")
        print("\n".join(f"  • {p}" for p in problems))
        if status != 0 and not any(c.result == "Failed" for s in suites for c in s.cases):
            print(log_errors())
        print(f"  Log completo: {LOG.relative_to(ROOT)}")
        return 1

    print("✓ Regressão passou." if full_run else "✓ Passou (execução parcial: não conta como regressão aprovada).")
    if full_run and not args.ci:
        tree_after = tested_tree()
        if tree_after and tree_after == tree_before:
            write_record(record, tree_after, sum(len(s.cases) for s in suites))
    return 0


if __name__ == "__main__":
    arguments = sys.argv[1:]
    passthrough = []
    if "--" in arguments:
        split = arguments.index("--")
        arguments, passthrough = arguments[:split], arguments[split + 1:]
    sys.exit(main(arguments, passthrough))
