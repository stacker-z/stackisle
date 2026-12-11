# mk/ — Makefile extensions

Every `mk/*.mk` file is auto-included by the root `Makefile` (`-include mk/*.mk`).
Add a new stack (Magento, Kubernetes, Terraform, Redis, ...) without touching the core:

```make
# mk/redis.mk
##@ Redis
.PHONY: redis-start redis-stop

redis-start: ## Start the Redis container
	@bash scripts/redis/redis.sh start

redis-stop: ## Stop the Redis container
	@bash scripts/redis/redis.sh stop
```

Conventions:
- Prefix targets with the stack name (`redis-*`, `k8s-*`) to avoid clashes.
- Put `## description` after the target so it shows in `make help`; `##@ Title` starts a section.
- Stack scripts live in `scripts/<stack>/` and `source scripts/lib/common.sh` (for `.env`,
  output helpers, `compose()`) — never duplicate that logic.
- Ports, hosts and paths come from `.env` with defaults; generated files go under `INSTALL_DIR`.
- Cover macOS, Linux and Windows (Git Bash) — and the prereq installers if new tools are needed.
- Hook into the default flow only if asked, with extra prerequisites, e.g. `all: redis-start`.
- Uninstall must remove only the stack's own named items (tag hosts lines `# stackisle-<stack>`).
