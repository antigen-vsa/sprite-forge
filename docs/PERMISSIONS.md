# 🔐 Permissions — {{APP_NAME}}

This file lists every Android permission the app can request, why it is needed and when the user is asked. It is part of the app's transparency promise: no hidden permissions, no background data collection.

## Permission table

| Permission | Protection level | Required | Why it is needed | User prompt |
| --- | --- | --- | --- | --- |
| `android.permission.{{PERMISSION_1}}` | Normal / Dangerous | Yes | {{WHY}} | {{WHEN}} |
| `android.permission.{{PERMISSION_2}}` | Normal / Dangerous | No | {{WHY}} | {{WHEN}} |

## Rules

- Ask for a dangerous permission **only when the feature is used**, never on first launch.
- Explain in one sentence why the permission is needed before opening the system dialog.
- If the user denies a permission, the app keeps working with the feature disabled.
- Permissions removed from the manifest must also be removed from this table.

## Data handling

- Data stays on-device by default.
- Nothing is uploaded, shared or sold unless the user explicitly exports or enables a sync feature.
- See [`PRIVACY.md`](PRIVACY.md) for the full policy.

## How to verify

```bash
# Inspect permissions of a built APK
aapt dump permissions path/to/app-release.apk
```