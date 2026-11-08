#!/usr/bin/env bash
# Kiểm tra: các tệp SQL chạy theo nhiều thứ tự, chạy lại nhiều lần đều không lỗi và không làm hàm/view quay về bản cũ.
set -uo pipefail
R=$(cd "$(dirname "$0")/../.." && pwd); M=$R/supabase/migrations; PGBIN=/usr/lib/postgresql/16/bin
W=$(mktemp -d); chown postgres "$W"; chmod 700 "$W"
su postgres -c "$PGBIN/initdb -D $W -A trust >/dev/null"; su postgres -c "$PGBIN/pg_ctl -D $W -o '-p 54397 -k /tmp' -l $W/log -w start >/dev/null"
trap "su postgres -c '$PGBIN/pg_ctl -D $W -m immediate stop >/dev/null'; rm -rf $W" EXIT
P="psql -h /tmp -p 54397 -U postgres -v ON_ERROR_STOP=1 -q"; $P -c "create database t"; P="$P -d t"
loi=0
run(){ if $P -f "$M/$1" >/dev/null 2>"$W/err"; then echo "   OK   $1"; else echo "   LỖI  $1: $(grep ERROR "$W/err" | head -1)"; loi=1; fi; }
$P -f "$R/supabase/tests/shim.sql" >/dev/null 2>&1
echo "== Lần đầu: 01, 03, 04, 06 (bỏ qua 05), 07, rồi 05"; for f in 01_schema 03_danh_muc_vat_tu 04_thong_bao_day_va_sao_luu_tu_dong 06_khoi_luong_hop_dong_thanh_toan 07_ke_toan_gd1_hop_dong_bao_hanh 05_thong_tin_hop_dong; do run $f.sql; done
echo "== Chạy lại theo thứ tự ngược và lộn xộn"; for f in 07_ke_toan_gd1_hop_dong_bao_hanh 06_khoi_luong_hop_dong_thanh_toan 05_thong_tin_hop_dong 04_thong_bao_day_va_sao_luu_tu_dong 03_danh_muc_vat_tu 06_khoi_luong_hop_dong_thanh_toan 05_thong_tin_hop_dong 07_ke_toan_gd1_hop_dong_bao_hanh 03_danh_muc_vat_tu; do run $f.sql; done
echo "== Hàm và view vẫn là bản mới nhất"
kt(){ v=$($P -Atc "$2"); if [ "$v" = "t" ]; then echo "   OK   $1"; else echo "   LỖI  $1"; loi=1; fi; }
kt "phục hồi gồm cột tạm ứng/bảo hành (07)" "select position('tam_ung_ty_le' in pg_get_functiondef('public.phuc_hoi_sao_luu(jsonb)'::regprocedure))>0"
kt "phục hồi gồm bảng thanh toán (06)" "select position('thanh_toan' in pg_get_functiondef('public.phuc_hoi_sao_luu(jsonb)'::regprocedure))>0"
kt "sao lưu gồm hạng mục hợp đồng (06)" "select position('hang_muc_hop_dong' in pg_get_functiondef('public.tao_du_lieu_sao_luu()'::regprocedure))>0"
kt "dấu vết áp dụng cho hạng mục (06)" "select position('hang_muc_hop_dong' in pg_get_functiondef('public.dat_dau_vet()'::regprocedure))>0"
kt "bảng tổng quan có cột 07 (tong_da_nhan)" "select exists (select 1 from information_schema.columns where table_name='v_tong_quan_cong_trinh' and column_name='tong_da_nhan')"
kt "chưa thanh toán đã trừ tạm ứng (07)" "select position('tam_ung_thuc_nhan' in pg_get_viewdef('public.v_tong_quan_cong_trinh'::regclass))>0"
kt "trạng thái mới được chấp nhận" "select pg_get_constraintdef(oid) like '%dang_bao_hanh%' from pg_constraint where conname='cong_trinh_trang_thai_check'"
echo "== Chạy 07 khi chưa có 06 phải báo rõ"
$P -c "drop table hang_muc_hop_dong cascade" >/dev/null 2>&1
if $P -f "$M/07_ke_toan_gd1_hop_dong_bao_hanh.sql" >/dev/null 2>"$W/err"; then echo "   LỖI  lẽ ra phải báo"; loi=1; else echo "   OK   báo: $(grep -o 'Hãy chạy tệp 06[^"]*' "$W/err" | head -1)"; fi
[ $loi = 0 ] && echo "===== THỨ TỰ CHẠY: TẤT CẢ ĐẠT =====" || { echo "===== CÓ LỖI ====="; exit 1; }
