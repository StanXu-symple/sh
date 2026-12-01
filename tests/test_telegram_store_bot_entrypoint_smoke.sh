#!/bin/bash
# 验证 kejilion.sh 对 telegramStoreBot 与本地跳过刷新模式的参数分发行为
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script_path="${project_root}/kejilion.sh"

# 1. 验证 refresh_apps_catalog 在 KJ_APPS_SKIP_REFRESH=1 时支持按应用名校验 .conf
refresh_body="$(
	awk '
		/^refresh_apps_catalog\(\) \{/ { capture=1 }
		capture { print }
		capture && /^}$/ { exit }
	' "$script_path"
)"
[ -n "$refresh_body" ]
eval "$refresh_body"

tmp_root="$(mktemp -d)"
trap 'rm -rf -- "$tmp_root"' EXIT
export HOME="${tmp_root}/home"
mkdir -p "${HOME}/apps"
gh_proxy=""

export KJ_APPS_SKIP_REFRESH=1
if refresh_apps_catalog telegramStoreBot >/dev/null 2>&1; then
	echo "expected missing telegramStoreBot.conf to fail under KJ_APPS_SKIP_REFRESH=1" >&2
	exit 1
fi

touch "${HOME}/apps/telegramStoreBot.conf"
refresh_apps_catalog telegramStoreBot >/dev/null

# 无参调用仍默认检查 auto-x.conf，保持向后兼容
if refresh_apps_catalog >/dev/null 2>&1; then
	echo "expected missing auto-x.conf to fail on default no-arg call" >&2
	exit 1
fi
touch "${HOME}/apps/auto-x.conf"
refresh_apps_catalog >/dev/null

# 2. 验证顶层 CLI case 分支包含 telegramStoreBot 与 CLIProxyAPI 快捷入口
cli_tail="$(tail -n 120 "$script_path")"
printf '%s\n' "$cli_tail" | grep -F 'telegramStoreBot)' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'linux_panel telegramStoreBot' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'CLIProxyAPI)' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'linux_panel CLIProxyAPI' >/dev/null

echo "telegram_store_bot_entrypoint_smoke=pass"
