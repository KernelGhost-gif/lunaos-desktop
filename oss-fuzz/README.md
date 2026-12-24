# Google OSS-Fuzz integration

This directory contains the project files intended for projects/lunaos-desktop/ in google/oss-fuzz:

- project.yaml — project metadata and sanitizer configuration.
- Dockerfile — Ubuntu 24.04 OSS-Fuzz builder image and source checkout.
- build.sh — builds the shell's C++ libFuzzer target using the supplied OSS-Fuzz compiler and engine variables.

The target fuzzes the same bounded freedesktop .desktop entry parser used by the installed-application catalogue. It is deliberately independent of Qt so OSS-Fuzz can instrument it without building the entire desktop stack.

## Required maintainer action

Before upstream submission, replace REPLACE_WITH_MAINTAINER_GOOGLE_ACCOUNT_EMAIL in project.yaml with a real maintainer Google-account email. A placeholder is not acceptable for OSS-Fuzz onboarding.

Then copy these three files into projects/lunaos-desktop/ in a checkout of google/oss-fuzz and submit an upstream pull request. The project is not enrolled in Google's hosted fuzzing service until that PR is accepted.

## Local validation

~~~sh
python3 infra/helper.py build_fuzzers lunaos-desktop
python3 infra/helper.py check_build lunaos-desktop
python3 infra/helper.py run_fuzzer lunaos-desktop desktop_entry_fuzzer
~~~

For fast repository-local testing, run the LunaOS shell fuzz smoke GitHub Actions workflow.
