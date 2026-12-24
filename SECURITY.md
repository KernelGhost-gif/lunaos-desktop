# Security Policy — LunaOS Desktop Shell

## Scope

This repository contains the LunaOS desktop shell and its supporting user-space UI services. The operating-system security core is maintained separately in [KernelGhost-gif/lunaos](https://github.com/KernelGhost-gif/lunaos).

Do not assume that a shell-side prompt or UI state is a security boundary. Sensitive operations must be authorized and enforced by the separate OS/runtime core and the underlying kernel.

## Reporting a vulnerability

Use GitHub's private vulnerability reporting feature for this repository when available. Do not publish exploitable details in a public issue before maintainers have had a reasonable opportunity to investigate.

For vulnerabilities in the separate LunaOS core, report through that repository's security-reporting process.

A useful report includes the affected commit, operating-system and Qt versions, reproduction steps, observed impact and a suggested mitigation. Do not include real credentials or private user data.

## Project status

LunaOS Desktop is an early-stage project and is not currently a production-secure operating system. Do not use it to protect sensitive data or run hostile workloads.
