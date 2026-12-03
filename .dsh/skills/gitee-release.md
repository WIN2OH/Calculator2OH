---
name: gitee-release
category: release
description: Publish a release (tag + Release + asset) to Gitee entirely via API — no browser needed
tags: [gitee, release, publish, api, curl, git]
version: 1.0.0
added: 2026-11-13
---

# Gitee Release 自动发布（无需浏览器）

## Why this exists

`git push` only pushes code and tags to Gitee — it does **not** create a Release. A Gitee
Release (发行版) is a platform-side object that must be created either manually in the web
UI or via the Gitee OpenAPI. This skill automates the API path so a release can be published
headlessly (no browser, no web-access skill needed).

## Prerequisites

1. **Gitee Personal Access Token** with `projects` write scope. Treat as a secret: pass it
   via environment variable, never hardcode it.
   ```bash
   export GITEE_TOKEN="your_private_token"
   ```
2. A Gitee repository must already exist: `{owner}/{repo}` (e.g. `system_administrator/homocalc`).
   The API cannot create the repository for you.
3. `curl` (or any HTTP client). PowerShell users can use `curl.exe` to avoid the `curl` alias.

## Base URL

All endpoints live under `https://gitee.com/api/v5`.

## Verified endpoints

### 1. Create the release

```
POST https://gitee.com/api/v5/repos/{owner}/{repo}/releases
```

Form fields:
- `access_token` — your token (or `Authorization: token <GITEE_TOKEN>` header)
- `tag_name` — the tag to attach, e.g. `v1.0.0` (must exist or be created before/with push)
- `name` — release title, usually same as `tag_name`
- `body` — release notes (markdown)
- `prerelease` — `false` for stable, `true` for pre-release
- `target_commitish` — branch/commit the tag points at, e.g. `main`

Response JSON contains the release `id` (needed for step 2).

### 2. Upload a file as a release asset

```
POST https://gitee.com/api/v5/repos/{owner}/{repo}/releases/{release_id}/attach_files
```

Form fields:
- `access_token` — your token
- `file` — the file to attach (`-F "file=@/path/to/artifact"`)

### 3. (Optional) Verify

```
GET https://gitee.com/api/v5/repos/{owner}/{repo}/releases
```
List releases to confirm the new one and its assets.

## Full workflow script (bash)

```bash
#!/usr/bin/env bash
set -euo pipefail

OWNER="system_administrator"
REPO="homocalc"
TAG="v1.0.0"
HAP="HomoCalc/entry/build/release/outputs/default/entry-default-signed.hap"
APP="HomoCalc/build/outputs/release/HomoCalc-release-signed.app"
NOTES="Release notes for $TAG"

# 0) Build BOTH artifacts first — a plain `devecocli build` only emits the HAP
(cd HomoCalc && node tools/build-release.mjs)
test -f "$HAP" && test -f "$APP"

# 1) Tag + push code and tag (creates the tag Gitee Release will point at)
git tag -a "$TAG" -m "$NOTES"
git push origin "$TAG"
git push origin main

# 2) Create the release, capture the id
RESP=$(curl -sS -X POST "https://gitee.com/api/v5/repos/$OWNER/$REPO/releases" \
  -H "Authorization: token $GITEE_TOKEN" \
  -d "tag_name=$TAG" \
  -d "name=$TAG" \
  -d "body=$NOTES" \
  -d "prerelease=false" \
  -d "target_commitish=main")
RELEASE_ID=$(echo "$RESP" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)
echo "release id: $RELEASE_ID"

# 3) Upload both artifacts (one call per file)
for ARTIFACT in "$HAP" "$APP"; do
  curl -sS -X POST "https://gitee.com/api/v5/repos/$OWNER/$REPO/releases/$RELEASE_ID/attach_files" \
    -H "Authorization: token $GITEE_TOKEN" \
    -F "file=@$ARTIFACT"
done
```

Every release ships two assets: the HAP (single-module install package) and the APP (App Pack used
for distribution/store submission). Both are produced by the product build; the `.app` lives under
`HomoCalc/build/` which is Git-ignored, so it is a release attachment only.

## Certificates

Signing material is never in the repository. `HomoCalc/build-profile.json5` is Git-ignored and holds
the machine-local `signingConfigs` (certificate, profile, keystore and encrypted passwords).

`build-profile.json5` defines two products over the same codebase:

| Product | Signing config | Use |
|---|---|---|
| `default` | local debug certificate | `devecocli build` / `run`, emulator installs |
| `release` | publish certificate | release builds only |

Do **not** point `default` at the publish certificate. A publish-signed HAP cannot be installed on a
local device — its profile is not provisioned for it, and `hdc install` fails with
`install sign info inconsistent`. Keep the split: debug for local work, `release` for publishing.

## Edge cases

- **Tag must exist before creating the release.** Create + push the tag first, or Gitee
  returns a tag-not-found error.
- **Asset naming**: the uploaded file keeps its filename. Rename it first if you need a
  specific name, e.g. `homocalc-$TAG.hap`.
- **PowerShell**: use `curl.exe` (not `curl`, which aliases `Invoke-WebRequest`) and quote
  URLs. The `-F "file=@..."` form works the same.
- **Already-existing tag**: re-running with the same `tag_name` fails. Bump the tag or
  delete it first (`git tag -d "$TAG" && git push origin :"$TAG"`).

## Notes for the agent

- The token is a secret the human supplies; never generate or store it in the repo.
- This skill is for the API path only. If the human asks to operate the Gitee web UI
  (login, draft release, upload in browser), use the `web-access` skill instead.
