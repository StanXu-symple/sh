#!/bin/bash
# 验证 kejilion.sh 面向接口的「9. 关联多域名访问」机制（端点发现、单项绑定、批量跳过绑定与解绑回调）
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
script_path="${project_root}/kejilion.sh"

extract_fn() {
	local fn_name="$1"
	awk -v name="${fn_name}() {" '
		$0 == name { capture=1 }
		capture { print }
		capture && /^}$/ { exit }
	' "$script_path"
}

collect_fn="$(extract_fn docker_app_collect_domain_endpoints)"
bind_fn="$(extract_fn docker_app_bind_single_endpoint)"
manage_fn="$(extract_fn docker_app_manage_multi_domains)"
plus_fn="$(extract_fn docker_app_plus)"
web_del_fn="$(extract_fn web_del)"

[ -n "$collect_fn" ]
[ -n "$bind_fn" ]
[ -n "$manage_fn" ]
[ -n "$plus_fn" ]
[ -n "$web_del_fn" ]

# 静态校验 docker_app_plus 与 web_del 中的接口挂钩点
printf '%s\n' "$plus_fn" | grep -F 'if docker_app_collect_domain_endpoints >/dev/null 2>&1; then' >/dev/null
printf '%s\n' "$plus_fn" | grep -F '9. 关联多域名访问' >/dev/null
printf '%s\n' "$plus_fn" | grep -F 'docker_app_after_choose_port || return 1' >/dev/null
printf '%s\n' "$plus_fn" | grep -F 'docker_app_manage_multi_domains || action_status=1' >/dev/null
printf '%s\n' "$web_del_fn" | grep -F 'docker_app_on_domain_unbound "$yuming"' >/dev/null

# 加载多域名管理核心函数进行沙盒行为验证
eval "$collect_fn"
eval "$bind_fn"
eval "$manage_fn"

# 1. 未定义 docker_app_domain_endpoints 的单端口应用不应暴露多域名端点
if docker_app_collect_domain_endpoints >/dev/null 2>&1; then
	echo "expected single-port app without hook to return non-zero" >&2
	exit 1
fi

# 2. 模拟双端口应用接口实现与宿主机反代桩函数
tmp_dir="$(mktemp -d)"
trap 'rm -rf -- "$tmp_dir"' EXIT
call_log="${tmp_dir}/calls.log"
: > "$call_log"

app_name="Telegram Store Bot"
docker_name="telegram-store-bot"
docker_app_service=""
gl_kjlan=""
gl_huang=""
gl_bai=""
ipv4_address="203.0.113.10"
ipv6_address=""
BOUND_SHOP=""
BOUND_ADMIN=""
MOCK_ADD_YUMING="shop.example.com"
MOCK_DEL_DOMAIN="shop.example.com"

docker_app_domain_endpoints() {
	printf 'shop|Web 前台商城|18081|/|%s\n' "$BOUND_SHOP"
	printf 'admin|管理后台与 Webhook 回调|18082|/admin|%s\n' "$BOUND_ADMIN"
}

docker_app_on_domain_bound() {
	printf 'bound:%s:%s:%s\n' "$1" "$2" "$3" >> "$call_log"
	case "$1" in
		shop) BOUND_SHOP="$2" ;;
		admin) BOUND_ADMIN="$2" ;;
	esac
}

docker_app_on_domain_unbound() {
	printf 'unbound:%s\n' "$1" >> "$call_log"
	[ "$BOUND_SHOP" = "$1" ] && BOUND_SHOP=""
	[ "$BOUND_ADMIN" = "$1" ] && BOUND_ADMIN=""
	return 0
}

ip_address() { :; }

add_yuming() {
	yuming="$MOCK_ADD_YUMING"
	return 0
}

ldnmp_Proxy() {
	printf 'proxy:%s->%s:%s\n' "$1" "$2" "$3" >> "$call_log"
	return 0
}

block_container_port() {
	printf 'block:%s:%s\n' "$1" "$2" >> "$call_log"
	return 0
}

kpanel_app_write_access_mode() {
	printf 'access_mode:%s\n' "$1" >> "$call_log"
	return 0
}

web_del() {
	printf 'web_del:%s\n' "$MOCK_DEL_DOMAIN" >> "$call_log"
	docker_app_on_domain_unbound "$MOCK_DEL_DOMAIN"
	return 0
}

export KJ_APP_MULTI_DOMAIN_ONCE=1

# 场景 A: 选择 1 单独绑定前台商城域名
docker_app_manage_multi_domains <<< "1" >/dev/null
[ "$BOUND_SHOP" = "shop.example.com" ]
grep -Fx 'proxy:shop.example.com->127.0.0.1:18081' "$call_log" >/dev/null
grep -Fx 'bound:shop:shop.example.com:18081' "$call_log" >/dev/null
grep -Fx 'block:telegram-store-bot:203.0.113.10' "$call_log" >/dev/null
grep -Fx 'access_mode:domain_only' "$call_log" >/dev/null

# 场景 B: 选择 a 批量配置（第一项回车跳过，第二项绑定管理后台域名）
batch_input="$(printf 'a\n\nadmin.example.com\n')"
docker_app_manage_multi_domains <<< "$batch_input" >/dev/null
[ "$BOUND_SHOP" = "shop.example.com" ]
[ "$BOUND_ADMIN" = "admin.example.com" ]
grep -Fx 'proxy:admin.example.com->127.0.0.1:18082' "$call_log" >/dev/null
grep -Fx 'bound:admin:admin.example.com:18082' "$call_log" >/dev/null

# 场景 C: 选择 d 解绑删除指定域名并触发 unbound 回调
docker_app_manage_multi_domains <<< "d" >/dev/null
[ -z "$BOUND_SHOP" ]
[ "$BOUND_ADMIN" = "admin.example.com" ]
grep -Fx 'unbound:shop.example.com' "$call_log" >/dev/null

echo "multi_domain_app_endpoints_smoke=pass"
