# 🔒 Security Policy

## Supported versions

Security fixes are applied to the latest release only.

| Version | Supported |
| --- | --- |
| latest | ✅ |
| older | ❌ |

## Reporting a vulnerability

**Please do not open a public issue for security problems.**

Use GitHub's private vulnerability reporting: go to the **Security** tab of this repository → **Report a vulnerability**.

Please include:

- A description of the issue and its impact.
- Steps to reproduce (proof of concept is welcome).
- The app version / commit where it was found.

You can expect an initial reply within a few days. Please give time for a fix before public disclosure.

## Scope

In scope: the app itself, its CI workflows, and release artifacts.
Out of scope: vulnerabilities in third-party dependencies without a practical exploit path, and issues requiring a rooted/compromised device unless clearly relevant.

## Good practices in this repository

- Secrets never enter the repository; they are stored in GitHub Actions Secrets.
- CI runs a full-history secret scan (`gitleaks`) before every build.
- Secret scanning and push protection are enabled on GitHub.
- Release keys exist only inside a temporary runner workspace during the signing job.
