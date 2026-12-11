---
name: stackisle
description: >
  Expert skill for the stackisle AEMaaCS local developer environment in this repository.
  Use it whenever the user mentions: running, debugging, stopping or uninstalling the local
  AEM setup; any script in scripts/ (00–09, urls, wknd, uninstall, set-paths); Makefile
  targets or adding a new stack under mk/; AEM Author/Publish not starting or stopping;
  Dispatcher config, cache, cached files or purging/flushing the cache; the nginx SSL proxy
  and custom https domains; docker-compose; the SDK zip (SDK_DIR/INSTALL_DIR); SSL certs and
  mkcert; hosts file or no-sudo access; ports 4502/4503/9999; run modes; Java version errors;
  prereq installers for mac/linux/windows. Also for AEM architecture questions: OSGi, Sling
  models, HTL, vhost/farm files, filters, cache rules, rewrites. When in doubt, use it.
  Not for general programming questions unrelated to AEM or this repo.
---

# stackisle skill

Project facts, layout, entry points and conventions are in `AGENTS.md` (repo root) — treat
them as binding. This skill adds **how to work** and **task recipes**. Details live in
`references/` — load the matching file before answering (table at the bottom).

## Working agreement (non-negotiable)

- **The user runs every command.** Never execute setup, test or verification commands. Give
  the exact command, say what it does, what output to look for, and how to undo it — then
  wait for the pasted output before the next step.
- **One step at a time.** Flag anything that changes the system (sudo, hosts file, Docker
  images/volumes, ports, deleting files) *before* the user runs it.
- **Only real things.** Use targets and scripts that exist (see `AGENTS.md` → Entry points,
  or check the `Makefile`). Never invent a target, script, flag or stack; if something
  doesn't exist, say so and offer to build it.
- **Never** suggest `kill -9` for AEM, `-XX:MaxPermSize`, a JDWP bind other than `127.0.0.1`,
  Java below `JAVA_REQUIRED` (21), or a hardcoded SDK version, port, domain or path.

## How to answer

1. **Classify**: error/diagnosis → `references/troubleshooting.md`; dispatcher config/cache →
   `references/dispatcher-config.md`; script/Makefile change → `references/script-guide.md`;
   AEM concepts → `references/aem-concepts.md`.
2. **Diagnose before fixing**: ask for the quick checks below (only the ones that matter).
3. **Prefer `make` targets** over raw `bash scripts/...`, and `make urls` / `make smoke`
   over hand-typed URLs (ports and domains come from `.env`).
4. **Each step** = command → what it does → what to look for → how to undo.

## Quick checks (ask the user to run the relevant ones)

```bash
make health                            # every hop: Author, Publish, containers, dispatcher, domains, hosts, cert
make smoke                             # SMOKE_PATH on every hop, prints each curl it runs
make urls                              # every URL of this setup, from .env
make paths                             # where everything is (SDK_DIR / INSTALL_DIR)
bash scripts/06-start-aem.sh status    # real java PIDs (adopts instances started by hand)
java -version                          # must be >= JAVA_REQUIRED (21), or set JAVA_HOME in .env
docker ps -a --filter name=aem         # aem-dispatcher + aem-nginx
make logs-author | logs-publish | logs-dispatcher | logs-nginx
```

## Task recipes

| User wants to… | Answer with |
|---|---|
| Full setup / start fresh | `make` (prereq → sdk → certs → dispatcher → nginx → hosts → start → wait). Verify prereq installers first (`make prereq`). |
| Add / change a domain | Edit `CUSTOM_DOMAINS` in `.env` → `make certs` (regenerates automatically when domains change) → `make nginx` → `make hosts` (sudo) → `make reload-nginx` → `make smoke`. No script edits. |
| Change a port | `make stop` **first** (AEM is found by its port-named jar `aem-<inst>-p<port>.jar`) → edit the `*_PORT` in `.env` → for an AEM port, `make instances` (adds the jar for the new port next to the existing `crx-quickstart/`) → `make start` → `make smoke`. Dispatcher/nginx ports only need `make stop` / edit / `make start`. |
| No sudo / no hosts-file access | `make browser-no-admin` — Chrome/Edge only, scoped to that window; Safari still needs `make hosts`. |
| AEM won't stop | `make stop-aem`: SIGTERM, waits with **no timeout** until Oak has closed. Never `kill -9` (repository/index corruption). Watch `make logs-author`. |
| AEM won't start | `make start-aem` prints the log tail; check Java 21, ports, `make logs-publish`. See troubleshooting. |
| Java version | Java 21+ (`JAVA_REQUIRED` in `.env`); point `JAVA_HOME` in `.env` at a 21 JDK; `make prereq`. |
| Edit dispatcher config | Edit `DISPATCHER_SRC_DIR` (default `INSTALL_DIR/dispatcher/src`) — never immutable files → `make dispatcher-validate` → `make stop-dispatcher start-dispatcher`. |
| Use own project's `dispatcher/src` | Set `DISPATCHER_SRC_DIR` in `.env` to that checkout (must already exist; never seeded; never deleted by uninstall) → `make dispatcher` → restart dispatcher. |
| See what's cached | Live cache is the Docker volume `aem-dispatcher-cache`, not a host folder: `docker exec aem-dispatcher find /mnt/var/www/html -type f \| sort`. `INSTALL_DIR/dispatcher/cache` is the validator's only. |
| Purge the cache / stale page | `make dispatcher-flush` (all) or `make dispatcher-flush CACHE_PATH=/content/<site>/<page>` (entry + renditions). No restart; refetched from Publish. Locally nothing auto-invalidates on publish. |
| Sample content | `make wknd`, or `make start-aem WKND=1`; `FORCE=1 make wknd` reinstalls. |
| Move SDK / install location | `make set-paths SDK_DIR=… INSTALL_DIR=…` (never moves files) → `make paths`. |
| Remove everything | `make uninstall` (asks; aborts if AEM still shutting down; keeps SDK zip, `.env`, custom `DISPATCHER_SRC_DIR`). `make clean` = generated certs/conf only. |
| Add a new stack (Redis, k8s, …) | `mk/<stack>.mk` (auto-included; see `mk/README.md`), scripts in `scripts/<stack>/` sourcing `scripts/lib/common.sh`, ports from `.env`, mac/linux/windows covered. |
| Magento / other planned stacks | Not in the repo (planned only). Say so; offer to build it as `mk/<stack>.mk` — don't invent scripts. |

## Script responsibilities

| Script | What it does |
|--------|-------------|
| `00-check-prereq.sh` | Validates Java ≥ `JAVA_REQUIRED` (21), Docker, tools, SDK zip, writable paths |
| `01-unpack-sdk.sh` | Finds `SDK_DIR/aem-sdk*.zip`, extracts versioned folder, locates quickstart jar |
| `02-create-author-publish.sh` | Copies quickstart jar → `INSTALL_DIR/author` and `/publish`, unpacks crx-quickstart |
| `03-create-cert.sh` | `INSTALL_DIR/certs/server.crt`+`.key`, SANs = all `CUSTOM_DOMAINS` (mkcert, else openssl); regenerates when domains change or `FORCE=1` |
| `04-install-dispatcher.sh` | Extracts dispatcher tools → `SDK_DIR/dispatcher-sdk-X.Y.Z/`, seeds `INSTALL_DIR/dispatcher/src`, loads image → `INSTALL_DIR/dispatcher/docker/image.env` |
| `05-create-nginx-config.sh` | Writes `INSTALL_DIR/nginx/conf.d/<domain>.conf` (container paths, → `aem-dispatcher:80`) |
| `06-start-aem.sh` | `start\|stop\|status [author\|publish]`. PID in `<inst>/aem.pid`, valid only if it is `java … -jar aem-<inst>-p<port>.jar` (stale PIDs dropped, running instances adopted). Start fails with the log tail if Java exits. Stop = SIGTERM + wait until exit, no timeout, never `kill -9` |
| `07-start-dispatcher.sh` | `start\|stop` dispatcher container (compose service `dispatcher`); `flush [<path>]` purges its cache (`make dispatcher-flush`) |
| `08-start-nginx.sh` | `start\|stop\|reload` nginx SSL container (compose service `nginx`) |
| `09-health-check.sh` | Checks every hop; `--wait` polls until healthy or `HEALTH_TIMEOUT` |
| `lib/common.sh` | Sourced by all scripts: .env, defaults, derived paths, SDK globs, `port_open`, `compose()` |
| `urls.sh` | `make urls` / `make smoke` |
| `install-wknd.sh` | `make wknd` / `make start-aem WKND=1`: WKND "all" package from GitHub → Package Manager on Author + Publish; waits for readiness without timeout; skips if installed |
| `set-paths.sh` | `make set-paths`: rewrites `SDK_DIR` / `INSTALL_DIR` in `.env` |
| `open-browser-no-admin.sh` | `make browser-no-admin`: Chrome/Edge with `--host-resolver-rules`, no hosts file |
| `uninstall.sh` | `make uninstall`: graceful AEM stop (aborts if still running), containers/images/volume, hosts, generated files |

## Run modes

| Instance | Jar (ports from `.env`) | Flags |
|----------|-----|-------|
| Author | `INSTALL_DIR/author/aem-author-p<AEM_AUTHOR_PORT>.jar` | `-r author,local` |
| Publish | `INSTALL_DIR/publish/aem-publish-p<AEM_PUBLISH_PORT>.jar` | `-r publish,local` |

Run modes and JVM opts come from `.env` (`AUTHOR_RUNMODE`, `PUBLISH_RUNMODE`, `AEM_JVM_OPTS`).

## When modifying any script in scripts/ or the Makefile

1. Read the script (and `references/script-guide.md`) first.
2. Source `scripts/lib/common.sh` — don't re-implement .env loading, globs, colours or `compose()`.
3. Generated files go under `INSTALL_DIR` via the derived variables (`CERTS_DIR`,
   `NGINX_CONF_DIR`, `DISPATCHER_*`) — never literal paths, never the project root.
4. Cross-platform: macOS bash 3.2 (no bash-4 features), no `/proc` (use `ps -ww`), no
   `ss`/`getent`/GNU-only flags (`sed -i`, `ls --time-style`); Git Bash on Windows rewrites
   `/paths` in arguments (`MSYS_NO_PATHCONV=1`). Update prereq installers for new tools.
5. Never renumber scripts; a new action for an existing service is a sub-command of its script,
   exposed as a `make` target with a `## description` (shows in `make help`).
6. Deletions: named items only; validate user-supplied paths (absolute, no `..`).
7. Keep scripts independently runnable; update the Makefile if inputs/outputs change.
8. Update the docs that move with code (see `AGENTS.md` → Conventions → Docs move with code)
   and add an eval to `evals/evals.json` for behaviour the agent must get right.
9. Don't run it yourself — give the user the command (`bash -x scripts/NN-name.sh` for debug
   output) and wait for the pasted result.

## Reference docs — read before answering

| File | Load when |
|------|-----------|
| `references/troubleshooting.md` | Any error, service not starting/stopping, Docker issues |
| `references/dispatcher-config.md` | vhost, farm, filters, cache rules, rewrites, inspecting/purging the cache |
| `references/script-guide.md` | Understanding or modifying scripts in `scripts/` or the Makefile |
| `references/aem-concepts.md` | AEM architecture, run modes, OSGi, Sling, HTL |

## Evals

`evals/evals.json` holds test prompts with expectations; `evals/run-evals.sh` answers them in
fresh read-only sessions with and without the docs, grades them in a separate session and
writes a scorecard. The user runs it, before and after a change (see `evals/README.md`). Add
an eval for every new rule or target — one that passes with the skill and fails without.
