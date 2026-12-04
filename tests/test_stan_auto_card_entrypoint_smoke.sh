#!/bin/bash
# 验证 kejilion.sh 对 stanAutoCard（含 app stanAutoCard 与快捷入口）的参数分发行为
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script_path="${project_root}/kejilion.sh"
cn_script_path="${project_root}/cn/kejilion.sh"

bash -n "$script_path"
bash -n "$cn_script_path"

# 1. 验证 refresh_apps_catalog 在 KJ_APPS_SKIP_REFRESH=1 时支持按 stanAutoCard 校验 .conf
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
if refresh_apps_catalog stanAutoCard >/dev/null 2>&1; then
	echo "expected missing stanAutoCard.conf to fail under KJ_APPS_SKIP_REFRESH=1" >&2
	exit 1
fi

touch "${HOME}/apps/stanAutoCard.conf"
refresh_apps_catalog stanAutoCard >/dev/null

# 2. 验证主脚本与中文脚本顶层 CLI case 分支均包含 app|apps 及 stanAutoCard 快捷入口
for target_script in "$script_path" "$cn_script_path"; do
	cli_tail="$(tail -n 140 "$target_script")"
	printf '%s\n' "$cli_tail" | grep -F 'stanAutoCard)' >/dev/null
	printf '%s\n' "$cli_tail" | grep -F 'linux_panel stanAutoCard' >/dev/null
	printf '%s\n' "$cli_tail" | grep -F 'app|apps)' >/dev/null
done

echo "stan_auto_card_entrypoint_smoke=pass"
