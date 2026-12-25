"""Fail closed if Gradle succeeded without executing the real Dart scenario."""
from pathlib import Path
from xml.etree import ElementTree

roots = (
    Path("mobile/build/app/outputs/androidTest-results"),
    Path("mobile/android/app/build/outputs/androidTest-results"),
)
cases = []
for root in roots:
    if root.exists():
        for report in root.rglob("TEST-*.xml"):
            cases.extend(ElementTree.parse(report).getroot().iter("testcase"))

scenario = [case for case in cases if "authenticated browse" in case.attrib.get("name", "")
            and "locked state" in case.attrib.get("name", "")]
if (len(scenario) != 1 or any(case.find(tag) is not None for case in cases
                              for tag in ("failure", "error", "skipped"))):
    raise SystemExit("Expected exactly one completed Android squad acceptance scenario; inspect Gradle results.")
print("PASS: Android instrumentation executed the complete Dart squad acceptance scenario.")
