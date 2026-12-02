#!/bin/bash
# 验证 kejilion.sh 对 museAnyConnect 与本地跳过刷新模式的参数分发行为
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script_path="${project_root}/kejilion.sh"

# 1. 验证 refresh_apps_catalog 在 KJ_APPS_SKIP_REFRESH=1 时支持按 museAnyConnect 校验 .conf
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
if refresh_apps_catalog museAnyConnect >/dev/null 2>&1; then
	echo "expected missing museAnyConnect.conf to fail under KJ_APPS_SKIP_REFRESH=1" >&2
	exit 1
fi

touch "${HOME}/apps/museAnyConnect.conf"
refresh_apps_catalog museAnyConnect >/dev/null

# 2. 验证顶层 CLI case 分支包含 museAnyConnect、telegramStoreBot 与 CLIProxyAPI 快捷入口
cli_tail="$(tail -n 130 "$script_path")"
printf '%s\n' "$cli_tail" | grep -F 'museAnyConnect)' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'linux_panel museAnyConnect' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'telegramStoreBot)' >/dev/null
printf '%s\n' "$cli_tail" | grep -F 'CLIProxyAPI)' >/dev/null

echo "muse_any_connect_entrypoint_smoke=pass"
