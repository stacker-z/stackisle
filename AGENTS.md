# stackisle — Agent Instructions

> The single source of truth for **any** AI coding agent working in this repo (Claude Code,
> Codex, Cursor, Copilot, Gemini, ...). Tool-specific files only add to it — `CLAUDE.md`
> imports this file. Follow every convention here without being asked, and read the
> relevant reference doc (bottom of this file) before answering AEM questions.

## Working agreement (applies on every machine)

- **The user runs every command.** The agent guides step by step, explains what each step
  does, how to check it and how to undo it, and edits scripts/docs — but does not execute
  setup, test or verification commands (not even in a scratch copy). When something must be
  checked, give the exact command and what to look for, then wait for the pasted output.
- One step at a time; flag anything that changes the system (sudo, hosts file, Docker
  images/volumes, ports) before the user runs it.
- **Only real targets and scripts.** Never invent a `make` target, script, flag or stack.
  If unsure, check the `Makefile` / `scripts/` (or ask the user for `make help`).
- **Continuing from another machine?** Read `docs/session-handoff.md` first if it exists
  (gitignored, local only) — it holds the current state, decisions and open items.

## What this project is

A cross-platform, one-command local developer environment for **Adobe Experience Manager
as a Cloud Service (AEMaaCS)**. The entry point is `make` (or the numbered scripts in
`scripts/`). It sets up and starts:

| Service     | URL (defaults — `make urls` prints the real ones) | Notes                       |
|-------------|--------------------------------------|--------------------------------------|
| Site        | https://dev-local-www-brand.com      | nginx SSL → Dispatcher → Publish     |
| Site        | https://dev-local-www-shop.brand.com | nginx SSL → Dispatcher → Publish     |
| Site        | https://dev-local-www-b2b.brand.com  | nginx SSL → Dispatcher → Publish     |
| Site        | https://dev-local-www-new.brand.com  | nginx SSL → Dispatcher → Publish     |
| AEM Author  | http://localhost:4502                | Run mode: `author,local`             |
| AEM Publish | http://localhost:4503                | Run mode: `publish,local`            |
| Dispatcher  | http://localhost:9999                | AEM Dispatcher container → Publish   |

Site URLs never carry a port — nginx (Docker) owns 443/80 and hides the dispatcher and AEM
Publish behind it. One site row per domain in `CUSTOM_DOMAINS` (one or more domains or
subdomains). Default credentials: **admin / admin**.

Only the **AEMaaCS** stack exists today. Other stacks (Magento/ACaaCS, Kubernetes, ...) are
planned, not in the repo — say so rather than inventing scripts for them.

## Project layout

```
stackisle/
├── AGENTS.md                    # This file — instructions for every AI agent
├── CLAUDE.md                    # Claude Code entry: imports AGENTS.md + Claude specifics
├── Makefile                     # Primary entry point: `make`, `make help`, `make stop`, etc.
├── mk/                          # Makefile extensions — every mk/*.mk is auto-included (README.md inside)
├── docker-compose.yml           # Docker services: aem-dispatcher + aem-nginx on aem-local-net
├── update-etc-hosts.sh          # Maps CUSTOM_DOMAINS → 127.0.0.1 (add|remove)
├── .env.example                 # Copy to .env and fill in before running
│
├── scripts/                     # Numbered setup steps — run in order
│   ├── lib/common.sh            # Shared: .env loading, defaults, SDK globs, compose() — source it
│   ├── 00-check-prereq.sh       # Validate Java 21+, Docker, tools, SDK zip, writable paths
│   ├── 01-unpack-sdk.sh         # Extract SDK_DIR/aem-sdk*.zip → SDK_DIR/aem-sdk-<ver>/
│   ├── 02-create-author-publish.sh  # Quickstart jar → INSTALL_DIR/author, /publish + unpack
│   ├── 03-create-cert.sh        # INSTALL_DIR/certs/server.crt+key (mkcert, else openssl)
│   ├── 04-install-dispatcher.sh # Dispatcher tools, seed INSTALL_DIR/dispatcher/src, load image
│   ├── 05-create-nginx-config.sh    # INSTALL_DIR/nginx/conf.d/<domain>.conf
│   ├── 06-start-aem.sh          # start|stop|status [author|publish] (graceful stop, PID check)
│   ├── 07-start-dispatcher.sh   # start|stop dispatcher container; flush [<path>] purges its cache
│   ├── 08-start-nginx.sh        # start|stop|reload nginx SSL container
│   ├── 09-health-check.sh       # Check every hop; --wait polls until healthy
│   ├── urls.sh                  # `make urls` / `make smoke`
│   ├── uninstall.sh             # `make uninstall` — revert everything (keeps zip, .env)
│   ├── install-wknd.sh          # `make wknd` / `start-aem WKND=1` — optional WKND sample site
│   ├── set-paths.sh             # `make set-paths` — write SDK_DIR / INSTALL_DIR into .env
│   └── open-browser-no-admin.sh # `make browser-no-admin` — admin-free alt to `make hosts`
│                                #   (Chrome/Edge --host-resolver-rules, scoped to that window only;
│                                #   no Safari equivalent — Safari still needs `make hosts`)
│
├── prereq/                      # Platform-specific prerequisite installers
│   ├── mac/      install-brew.sh, install-prereq.sh
│   ├── linux/    install-prereq.sh
│   └── windows/  install-choco.ps1, install-prereq.ps1
│
├── sdk/                         # SDK_DIR and INSTALL_DIR (both "./sdk" by default) — all gitignored
│   ├── aem-sdk-<ver>.zip        # ← you place this (SDK_DIR)
│   ├── aem-sdk-<ver>/           # unpacked SDK: quickstart jar + dispatcher tools (SDK_DIR)
│   ├── dispatcher-sdk-X.Y.Z/    # extracted dispatcher tools: validator, docker_run.sh, lib/ (SDK_DIR)
│   ├── author/  publish/        # jar + crx-quickstart/ (INSTALL_DIR)
│   ├── certs/                   # server.crt + server.key (INSTALL_DIR)
│   ├── nginx/conf.d/            # generated nginx server blocks (INSTALL_DIR)
│   └── dispatcher/              # (INSTALL_DIR)
│       ├── src/                 # vhost + farm config — edit these (seeded from SDK)
│       ├── docker/image.env     # dispatcher image + SDK path, read by compose
│       ├── logs/                # saved by `make logs-dispatcher`
│       └── cache/               # validator only (make dispatcher-validate) — NOT the live cache
│
│   Live dispatcher cache = Docker volume `aem-dispatcher-cache` (docroot /mnt/var/www/html
│   in the container) — inspect with `docker exec`, purge with `make dispatcher-flush`.
│   Nothing is created at the project root: no root author/ publish/ certs/ nginx/
│   dispatcher/ cache/ — those were the old layout. Only exception: the gitignored
│   stackisle-evals-result/ written by the eval runner (not by make).
│
├── docs/setup-guide.md          # Step-by-step guide (steps 1–12, checks, undo, pitfalls)
│
└── .claude/skills/stackisle/    # Agent skill (plain Markdown — usable by any agent)
    ├── SKILL.md                 # Workflow + task recipes
    ├── references/              # Detailed reference docs (see table below)
    └── evals/                   # Tests for the agent docs — see evals/README.md
        ├── evals.json           #   prompts + expectations
        └── run-evals.sh         #   with/without runs, separate grader → scorecard (user runs it)
```

## Entry points

```bash
make             # Full setup — preferred
make help        # List every target

# Individual steps (if something fails mid-way)
make prereq      # 00
make sdk         # 01 + 02
make certs       # 03  (regenerates when CUSTOM_DOMAINS changes; FORCE=1 to force)
make dispatcher  # 04
make nginx       # 05
make hosts       # /etc/hosts
make browser-no-admin  # alt to `make hosts` — no sudo, scoped to one Chrome/Edge window
make start       # 06 + 07 + 08
make health      # 09  (make wait = poll until healthy)

# Stop / restart
make stop                          # nginx → dispatcher → AEM (AEM graceful, waits)
make stop-aem                      # AEM only; bash scripts/06-start-aem.sh stop publish = one instance
make restart

# Other
make set-paths INSTALL_DIR=/opt/aem   # write SDK_DIR / INSTALL_DIR into .env (either or both)
make paths                         # show the resolved layout (read-only)
make dispatcher-validate           # Adobe validator (phases 1–3)
make dispatcher-flush              # purge the dispatcher cache (CACHE_PATH=/content/... for one subtree)
make reload-nginx                  # test + hot-reload nginx config
make urls                          # every URL, built from .env
make smoke                         # test SMOKE_PATH on every hop (prints the curl commands)
make logs-author | logs-publish | logs-dispatcher | logs-nginx
make wknd                          # optional: WKND sample site on Author + Publish
make start-aem WKND=1              # start AEM, wait until ready, then install WKND
make clean                         # remove generated certs/nginx conf/image ref (keeps AEM + SDK)
make uninstall                     # revert everything (asks)
```

## SDK file naming conventions

```
# Place the SDK zip in SDK_DIR (default sdk/) before running:
sdk/aem-sdk-2024.3.15168.20240313T183424Z-240200.zip

# 01-unpack-sdk.sh extracts it — zip unpacks into a versioned folder:
sdk/aem-sdk-2025.7.21772.20250730T182007Z-250600/
  ├── aem-sdk-quickstart-*.jar            ← cloned to author/ and publish/
  └── aem-sdk-dispatcher-tools-*-unix.sh  ← self-extracts to sdk/dispatcher-sdk-X.Y.Z/

# Always glob — never hardcode version strings (helpers in scripts/lib/common.sh):
find sdk/ -maxdepth 1 -type d -name "aem-sdk-*" | sort | tail -n 1
```

## Dispatcher architecture

```
Browser → https://dev-local-www-brand.com
           [nginx container  aem-nginx]
             cert:   INSTALL_DIR/certs/server.crt     (→ /etc/nginx/certs in the container)
             config: INSTALL_DIR/nginx/conf.d/        (→ /etc/nginx/conf.d)
             → http://aem-dispatcher:80   (same container as host http://localhost:9999)
                [AEM Dispatcher container  aem-dispatcher]
                  config: DISPATCHER_SRC_DIR (default INSTALL_DIR/dispatcher/src)
                          (→ /mnt/dev/src, applied by Adobe's import_sdk_config.sh hook —
                          compose mirrors bin/docker_run.sh)
                  cache:  volume aem-dispatcher-cache (→ /mnt/var/www, docroot …/html)
                  → http://host.docker.internal:4503
                     http://localhost:4503 AEM Publish (local Java process)
```

Inside the nginx container `localhost` is nginx itself, so nginx reaches the dispatcher by
its compose service name on `aem-local-net`; port 9999 is the dispatcher's host-side mapping
for direct browser/curl access.

## Platform support

| Platform | Prereq installer | Notes |
|----------|-----------------|-------|
| macOS | `prereq/mac/install-prereq.sh` | Homebrew-based; bash 3.2, no `/proc`, BSD tools |
| Linux | `prereq/linux/install-prereq.sh` | apt/dnf-based |
| Windows | `prereq/windows/install-prereq.ps1` | Chocolatey-based; make runs in Git Bash |

## Conventions (must follow)

- **Docker** (daemon running) is required.
- **Java 21+** required (`JAVA_REQUIRED=21` in `.env`). AEM SDK 2026.x quickstart refuses to
  start on 17 ("requires a Java Specification 21 VM"). Never suggest a lower version; if a
  future SDK demands more, raise `JAVA_REQUIRED` — scripts and installers follow it.
- **SDK zip lives in `SDK_DIR`** (default `sdk/`) — not the project root. Pattern: `aem-sdk*.zip`.
- **Never hardcode SDK version strings** — always use globs.
- **Scripts are numbered** (`00`–`09`) and must stay in order. Never renumber. New actions
  for an existing service go into its script as a sub-command (e.g. `07 … flush`).
- **Makefile is the primary interface** — suggest `make <target>`, not raw `bash scripts/`.
- **Cross-platform** — changes to any script must consider mac/linux/windows equivalents
  (bash 3.2 on macOS; Git Bash path conversion on Windows — `MSYS_NO_PATHCONV=1` for
  container paths).
- **Dispatcher tools** self-extract via `-unix.sh`; output dir is `sdk/dispatcher-sdk-X.Y.Z/`.
- **Scripts source `scripts/lib/common.sh`** for .env, defaults, globs and `compose()` —
  never duplicate that logic.
- **Never force-kill AEM** (`kill -9`) — stop is SIGTERM, then wait until the JVM has exited
  (no fixed timeout; `AEM_STOP_TIMEOUT=0`) so the Oak repository and indexes close cleanly.
  Never introduce arbitrary wait limits. Nothing may delete or restart a repository while
  its JVM runs.
- **JVM opts** — never add `-XX:MaxPermSize` (JVM refuses to start). Debug ports bind to
  `127.0.0.1` only — never `*` (an open JDWP port allows remote code execution).
- **Two paths are always configurable** in `.env`; everything else derives from them
  (`scripts/lib/common.sh`). Scripts use the derived variables, never literal paths.
  `make paths` prints the layout.
  ```
  SDK_DIR="./sdk"       # aem-sdk*.zip + unpacked aem-sdk-*/ + dispatcher-sdk-*/
  INSTALL_DIR="./sdk"   # author/ publish/ dispatcher/{src,docker,logs} certs/ nginx/conf.d/
  ```
  One optional third override exists: `DISPATCHER_SRC_DIR` — blank (default) uses
  `INSTALL_DIR/dispatcher/src` (seeded from the SDK); set it to point at an existing
  checkout's `dispatcher/src` instead (e.g. your own AEM project repo). That directory must
  already exist — `04-install-dispatcher.sh` never creates or seeds it, and `uninstall.sh`
  never deletes it. Dispatcher bin/tools always come from `SDK_DIR` regardless — only the
  vhost/farm *source config* is overridable.
- **Deletions are item-specific** — uninstall/clean/flush remove named stackisle files, never
  whole configurable directories, and process matching must target the java command line only.
  User-supplied paths are validated (absolute, no `..`) before any `rm`.
- **`.env` is the config input** for domains, ports and the cert name.
- **Nothing environment-specific is hardcoded** — hosts, IPs, ports, domains, test paths and
  credentials come from `.env` (defaults in `scripts/lib/common.sh`: `LOCAL_HOSTNAME`,
  `HOSTS_IP`, `*_PORT`, `CUSTOM_DOMAINS`, `SMOKE_PATH`, `AEM_LOGIN_PATH`, `AEM_ADMIN_*`,
  `WKND_*`). Scripts use the derived `AUTHOR_URL`, `PUBLISH_URL`, `DISPATCHER_URL`,
  `site_url <domain>`. In docs, prefer `make urls` / `make smoke` over hand-typed URLs.
  Fixed by design (not per-user): container names/ports inside Docker (`aem-dispatcher:80`,
  `host.docker.internal`, docroot `/mnt/var/www/html`) and the JDWP bind `127.0.0.1` (security).
- **Verify all prerequisite installers** before running `make`.
- **Make must stay extendable** ("stackisle" = an island of stacks). New stacks go in
  `mk/<stack>.mk` (auto-included; see `mk/README.md`), scripts in `scripts/<stack>/`.
- **Docs move with code** — a new or changed target/script updates `AGENTS.md`, `README.md`,
  `docs/setup-guide.md`, the skill (`SKILL.md` + the matching reference) and, for behaviour
  the agent should get right, an eval in `.claude/skills/stackisle/evals/evals.json`
  (see "Testing the agent docs" below).

## Testing the agent docs (evals)

`.claude/skills/stackisle/evals/` tests whether these docs steer an agent correctly: realistic
prompts with expectations, answered by fresh read-only sessions **with** and **without** the
docs, graded by a separate session. Like other tests, **the user runs them**:

```bash
EVAL_OUT=stackisle-evals-result/before bash .claude/skills/stackisle/evals/run-evals.sh   # before the change
EVAL_OUT=stackisle-evals-result/after  bash .claude/skills/stackisle/evals/run-evals.sh   # after it
```

When you change agent docs or add a feature: hand the user the *before* command first, make
the change plus a new or adjusted eval (it should pass with the docs and fail without), then
the *after* command. Compare the scorecards — no regressions, no-trigger evals still clean —
and put both totals in the pull request. Never grade your own answers in your own session.
How to read a scorecard: `.claude/skills/stackisle/evals/README.md`.

## Reference docs — read before answering, do not guess

| File | Load when |
|------|-----------|
| `.claude/skills/stackisle/SKILL.md` | Any task in this repo — workflow and task recipes |
| `.claude/skills/stackisle/references/aem-concepts.md` | AEM architecture, run modes, OSGi, Sling, HTL |
| `.claude/skills/stackisle/references/dispatcher-config.md` | Editing vhost, farm, cache rules, rewrites; inspecting/purging the cache |
| `.claude/skills/stackisle/references/troubleshooting.md` | Any error or service not starting |
| `.claude/skills/stackisle/references/script-guide.md` | Understanding or modifying any script in `scripts/` or the Makefile |
