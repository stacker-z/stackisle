#!/bin/bash
# ─────────────────────────────────────────────────────────────
# 07-start-dispatcher.sh [start|stop|flush [<path>]]
# Run the AEM Dispatcher container (docker compose service: dispatcher)
#   host :${DISPATCHER_PORT} → container :80 → host.docker.internal:${AEM_PUBLISH_PORT}
#
# flush [<path>]  Purge cached files from the dispatcher docroot (volume
#                 aem-dispatcher-cache). No path = everything, including .stat
#                 files. A path like /content/wknd/us/en removes that entry plus
#                 its renditions (en/, en.html, en.model.json, ...). Only cached
#                 copies are deleted — the dispatcher refetches them from Publish.
# ─────────────────────────────────────────────────────────────

set -e
source "$(dirname "$0")/lib/common.sh"

case "${1:-start}" in
  start)
    step "Starting AEM Dispatcher"
    require_docker
    [[ -f "$DISPATCHER_IMAGE_FILE" || -n "${DISPATCHER_IMAGE:-}" ]] \
      || fail "Dispatcher image unknown. Run: make dispatcher"
    [[ -n "$(ls -A "$DISPATCHER_SRC_DIR" 2>/dev/null)" ]] \
      || fail "$(rel "$DISPATCHER_SRC_DIR") is empty. Run: make dispatcher"

    if port_open "$DISPATCHER_PORT" && ! docker ps --format '{{.Names}}' | grep -qx aem-dispatcher; then
      fail "Port ${DISPATCHER_PORT} is used by another process. Change DISPATCHER_PORT in .env."
    fi

    compose up -d dispatcher
    ok "Dispatcher on ${CYAN}${DISPATCHER_URL}${RESET} → publish :${AEM_PUBLISH_PORT}"
    info "Logs: ${CYAN}make logs-dispatcher${RESET}"
    echo "" ;;
  stop)
    step "Stopping AEM Dispatcher"
    compose stop dispatcher 2>/dev/null || true
    compose rm -f dispatcher >/dev/null 2>&1 || true
    ok "Dispatcher stopped." ;;
  flush)
    sub="${2:-}"
    step "Purging dispatcher cache${sub:+ under ${sub}}"
    require_docker
    docker ps --format '{{.Names}}' | grep -qx aem-dispatcher \
      || fail "Dispatcher is not running. Run: make start-dispatcher"
    if [[ -n "$sub" ]]; then
      [[ "$sub" == /* && "$sub" != *..* ]] \
        || fail "CACHE_PATH must start with / and must not contain '..' (got: $sub)"
      sub="${sub%/}"
    fi

    # DOCROOT is set by Adobe's image; the fallback is its documented default.
    # MSYS_NO_PATHCONV stops Git Bash on Windows rewriting /content/... paths.
    # shellcheck disable=SC2016
    result="$(MSYS_NO_PATHCONV=1 compose exec -T -e SUB="$sub" dispatcher sh -c '
      root="${DOCROOT:-/mnt/var/www/html}"
      [ -d "$root" ] || { echo "ERR no docroot at $root"; exit 0; }
      before=$(find "$root" -type f | wc -l)
      if [ -z "$SUB" ]; then
        find "$root" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
      else
        rm -rf "$root$SUB" "$root$SUB".*
      fi
      after=$(find "$root" -type f | wc -l)
      echo "OK $root $before $after"
    ')" || fail "Could not run the purge inside aem-dispatcher (see the error above)."

    read -r status root before after <<<"$result"
    [[ "$status" == OK ]] || fail "${result#ERR }"
    ok "Removed $(( before - after )) cached file(s) from ${root}${sub} (${after} left in the cache)."
    info "The next request for each page is fetched again from Publish."
    echo "" ;;
  *) fail "Usage: $0 [start|stop|flush [<path>]]" ;;
esac
