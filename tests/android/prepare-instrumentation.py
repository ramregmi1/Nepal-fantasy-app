"""Configure Android instrumentation in the disposable CI checkout only."""
import os
from pathlib import Path

if not (os.environ.get("CI") == "true"
        and os.environ.get("NF_PHASE4_ANDROID_ACCEPTANCE") == "1"
        and os.environ.get("NF_PHASE4_HTTP_INTEGRATION") == "1"
        and os.environ.get("DB_DATABASE") == "fantasy_integration"
        and os.environ.get("DB_HOST") == "127.0.0.1"):
    raise SystemExit("Refusing non-CI instrumentation setup.")

root = Path("mobile")
pubspec = root / "pubspec.yaml"
source = pubspec.read_text()
assert source.count("dev_dependencies:\n") == 1
assert "integration_test:" not in source
pubspec.write_text(source.replace(
    "dev_dependencies:\n", "dev_dependencies:\n  integration_test:\n    sdk: flutter\n"
))

gradle = root / "android/app/build.gradle.kts"
source = gradle.read_text()
assert source.count("    defaultConfig {\n") == 1
assert "testInstrumentationRunner" not in source
source = source.replace(
    "    defaultConfig {\n",
    '    defaultConfig {\n        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"\n',
)
source += """
dependencies {
    // Match the pinned Flutter 3.29.3 integration_test runtime dependency graph.
    androidTestImplementation("junit:junit:4.12")
    androidTestImplementation("androidx.test:runner:1.2.0")
    androidTestImplementation("androidx.test:rules:1.2.0")
}
"""
gradle.write_text(source)

java = root / "android/app/src/androidTest/java/com/nepalfantasy/nepal_fantasy/MainActivityTest.java"
java.parent.mkdir(parents=True, exist_ok=True)
assert not java.exists()
java.write_text("""package com.nepalfantasy.nepal_fantasy;

import androidx.test.rule.ActivityTestRule;
import dev.flutter.plugins.integration_test.FlutterTestRunner;
import org.junit.Rule;
import org.junit.runner.RunWith;

@RunWith(FlutterTestRunner.class)
public class MainActivityTest {
    @Rule
    public ActivityTestRule<MainActivity> rule =
        new ActivityTestRule<>(MainActivity.class, true, false);
}
""")
