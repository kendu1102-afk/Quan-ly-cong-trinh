-- =====================================================================
-- Bổ sung 07 – KẾ TOÁN CÔNG TRÌNH, GIAI ĐOẠN 1: hợp đồng, tạm ứng, bàn giao, bảo hành, 5 trạng thái
-- Chạy trong Supabase > SQL Editor SAU 06. Chạy lại nhiều lần không hỏng dữ liệu.
-- Nguyên tắc: chỉ LƯU số liệu thực tế (tỷ lệ %, tiền thực nhận, ngày...). Các số TÍNH TỪ TỶ LỆ (tiền tạm ứng theo hợp đồng,
-- tiền bảo hành, tiền đang giữ lại, ngày kết thúc bảo hành...) được tính lại mỗi lần đọc, nên sửa giá trị hợp đồng
-- là mọi số liên quan tự đúng, còn dữ liệu thanh toán thực tế không bị đụng tới.
-- =====================================================================
do $$ begin
  if to_regclass('public.hang_muc_hop_dong') is null then
    raise exception 'Hãy chạy tệp 06_khoi_luong_hop_dong_thanh_toan.sql trước tệp 07';
  end if;
end $$;

alter table public.cong_trinh
  add column if not exists so_hop_dong text not null default '',
  add column if not exists ngay_ky_hop_dong date,
  add column if not exists tien_do text not null default '',
  add column if not exists ngay_ky_bb_ban_giao date,
  add column if not exists ma_so_thue_cdt text not null default '',
  add column if not exists ngay_hoan_thanh_thuc_te date,
  add column if not exists tam_ung_ty_le numeric(6,3) not null default 0,
  add column if not exists tam_ung_thuc_nhan numeric(18,0) not null default 0,
  add column if not exists ngay_nhan_tam_ung date,
  add column if not exists gia_tri_quyet_toan numeric(18,0),
  add column if not exists bao_hanh_ty_le numeric(6,3) not null default 0,
  add column if not exists ngay_bat_dau_bao_hanh date,
  add column if not exists thoi_han_bao_hanh_thang int,
  add column if not exists bao_hanh_trang_thai text not null default 'chua_den_han',
  add column if not exists bao_hanh_da_hoan_tra numeric(18,0) not null default 0;

-- 5 trạng thái theo yêu cầu (giữ thêm "Tạm dừng" của bản trước để không mất dữ liệu cũ)
alter table public.cong_trinh drop constraint if exists cong_trinh_trang_thai_check;
alter table public.cong_trinh add constraint cong_trinh_trang_thai_check
  check (trang_thai in ('chuan_bi','dang_thuc_hien','tam_dung','hoan_thanh','dang_bao_hanh','ket_thuc_bao_hanh'));

do $$
declare r record;
begin
  for r in select * from (values
    ('ck_ct_tam_ung_ty_le',   'tam_ung_ty_le between 0 and 100'),
    ('ck_ct_tam_ung_nhan',    'tam_ung_thuc_nhan >= 0'),
    ('ck_ct_quyet_toan',      'gia_tri_quyet_toan is null or gia_tri_quyet_toan >= 0'),
    ('ck_ct_bh_ty_le',        'bao_hanh_ty_le between 0 and 100'),
    ('ck_ct_bh_thoi_han',     'thoi_han_bao_hanh_thang is null or thoi_han_bao_hanh_thang between 0 and 240'),
    ('ck_ct_bh_hoan_tra',     'bao_hanh_da_hoan_tra >= 0'),
    ('ck_ct_bh_trang_thai',   $c$bao_hanh_trang_thai in ('chua_den_han','den_han','giai_ngan_mot_phan','da_giai_ngan')$c$),
    ('ck_ct_mst',             $c$ma_so_thue_cdt = '' or ma_so_thue_cdt ~ '^[0-9]{10}(-[0-9]{3})?$'$c$)
  ) v(ten, dk) loop
    if not exists (select 1 from pg_constraint where conname = r.ten and conrelid = 'public.cong_trinh'::regclass) then
      execute format('alter table public.cong_trinh add constraint %I check (%s)', r.ten, r.dk);
    end if;
  end loop;
end $$;

-- Bảng tổng quan: giữ nguyên các cột cũ, thêm cột mới ở cuối.
-- "Chưa thanh toán" = (giá trị quyết toán nếu đã có, nếu chưa thì giá trị hợp đồng) − tạm ứng đã nhận − tổng các lần thanh toán.
create or replace view public.v_tong_quan_cong_trinh with (security_invoker = true) as
select c.id as cong_trinh_id, c.ten, c.chu_dau_tu, c.nam, c.trang_thai, c.luu_tru,
       c.gia_tri_hop_dong, c.ngay_khoi_cong, c.ngay_hoan_thanh_dk,
       coalesce(v.tong, 0) as vt_tong, coalesce(v.co_hd, 0) as vt_co_hd, coalesce(v.khong_hd, 0) as vt_khong_hd,
       coalesce(k.tong, 0) as cp_tong, coalesce(k.co_hd, 0) as cp_co_hd,
       coalesce(k.hdkv, 0) as cp_hdkv, coalesce(k.khong_ct, 0) as cp_khong_ct,
       c.gia_tri_hop_dong - coalesce(v.tong, 0) - coalesce(k.tong, 0) as chenh_lech,
       c.so_hop_dong, c.ngay_ky_hop_dong, c.tien_do, c.ngay_ky_bb_ban_giao,
       td.gia_tri_thuc_hien, tt.tong_thanh_toan,
       coalesce(c.gia_tri_quyet_toan, c.gia_tri_hop_dong) - c.tam_ung_thuc_nhan - tt.tong_thanh_toan as chua_thanh_toan,
       c.ma_so_thue_cdt, c.ngay_hoan_thanh_thuc_te, c.gia_tri_quyet_toan,
       c.tam_ung_ty_le, round(c.gia_tri_hop_dong * c.tam_ung_ty_le / 100) as tam_ung_theo_hd,
       c.tam_ung_thuc_nhan, c.ngay_nhan_tam_ung,
       c.tam_ung_thuc_nhan + tt.tong_thanh_toan as tong_da_nhan,
       c.bao_hanh_ty_le, round(c.gia_tri_hop_dong * c.bao_hanh_ty_le / 100) as bao_hanh_tien,
       c.bao_hanh_da_hoan_tra,
       greatest(round(c.gia_tri_hop_dong * c.bao_hanh_ty_le / 100) - c.bao_hanh_da_hoan_tra, 0) as bao_hanh_giu_lai,
       coalesce(c.ngay_bat_dau_bao_hanh, c.ngay_ky_bb_ban_giao) as ngay_bat_dau_bao_hanh,
       c.thoi_han_bao_hanh_thang,
       (coalesce(c.ngay_bat_dau_bao_hanh, c.ngay_ky_bb_ban_giao) + make_interval(months => c.thoi_han_bao_hanh_thang))::date as ngay_ket_thuc_bao_hanh,
       c.bao_hanh_trang_thai
from cong_trinh c
left join (select cong_trinh_id, sum(thanh_tien) tong,
                  sum(thanh_tien) filter (where co_hoa_don) co_hd,
                  sum(thanh_tien) filter (where not co_hoa_don) khong_hd
           from phieu_nhap_vt where not da_xoa group by 1) v on v.cong_trinh_id = c.id
left join (select cong_trinh_id, sum(so_tien) tong,
                  sum(so_tien) filter (where chung_tu = 'co_hoa_don') co_hd,
                  sum(so_tien) filter (where chung_tu = 'hdkv') hdkv,
                  sum(so_tien) filter (where chung_tu = 'khong_chung_tu') khong_ct
           from chi_phi where not da_xoa group by 1) k on k.cong_trinh_id = c.id
left join public.v_tien_do_thuc_hien td on td.cong_trinh_id = c.id
left join public.v_thanh_toan_tong tt on tt.cong_trinh_id = c.id;

-- Phục hồi sao lưu: nhận thêm các cột mới (vẫn phục hồi được tệp sao lưu cũ chưa có các cột này)
create or replace function public.phuc_hoi_sao_luu(data jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n_ct int; n_vt int; n_pn int; n_cp int; n_pq int; n_tep int; n_dm int; n_hm int; n_tt int;
begin
  if not public.is_admin() then raise exception 'Chỉ Admin được phục hồi'; end if;
  if coalesce((data->>'phien_ban')::int, 0) <> 1 then raise exception 'Tệp sao lưu không hợp lệ'; end if;
  perform set_config('app.phuc_hoi', 'on', true);

  insert into cong_trinh (id, ten, chu_dau_tu, dia_diem, gia_tri_hop_dong, ngay_khoi_cong, ngay_hoan_thanh_dk,
                          nam, ghi_chu, trang_thai, luu_tru, so_hop_dong, ngay_ky_hop_dong, tien_do, ngay_ky_bb_ban_giao,
                          ma_so_thue_cdt, ngay_hoan_thanh_thuc_te, tam_ung_ty_le, tam_ung_thuc_nhan, ngay_nhan_tam_ung, gia_tri_quyet_toan,
                          bao_hanh_ty_le, ngay_bat_dau_bao_hanh, thoi_han_bao_hanh_thang, bao_hanh_trang_thai, bao_hanh_da_hoan_tra,
                          created_by, created_at, updated_by, updated_at, version)
  select x.id, x.ten, x.chu_dau_tu, x.dia_diem, x.gia_tri_hop_dong, x.ngay_khoi_cong, x.ngay_hoan_thanh_dk,
         x.nam, x.ghi_chu, x.trang_thai, x.luu_tru, coalesce(x.so_hop_dong, ''), x.ngay_ky_hop_dong, coalesce(x.tien_do, ''), x.ngay_ky_bb_ban_giao,
         coalesce(x.ma_so_thue_cdt, ''), x.ngay_hoan_thanh_thuc_te, coalesce(x.tam_ung_ty_le, 0), coalesce(x.tam_ung_thuc_nhan, 0), x.ngay_nhan_tam_ung, x.gia_tri_quyet_toan,
         coalesce(x.bao_hanh_ty_le, 0), x.ngay_bat_dau_bao_hanh, x.thoi_han_bao_hanh_thang, coalesce(x.bao_hanh_trang_thai, 'chua_den_han'), coalesce(x.bao_hanh_da_hoan_tra, 0), x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::cong_trinh, data->'cong_trinh') x
  on conflict (id) do update set ten=excluded.ten, chu_dau_tu=excluded.chu_dau_tu, dia_diem=excluded.dia_diem,
    gia_tri_hop_dong=excluded.gia_tri_hop_dong, ngay_khoi_cong=excluded.ngay_khoi_cong,
    ngay_hoan_thanh_dk=excluded.ngay_hoan_thanh_dk, nam=excluded.nam, ghi_chu=excluded.ghi_chu,
    trang_thai=excluded.trang_thai, luu_tru=excluded.luu_tru, so_hop_dong=excluded.so_hop_dong, ngay_ky_hop_dong=excluded.ngay_ky_hop_dong,
    tien_do=excluded.tien_do, ngay_ky_bb_ban_giao=excluded.ngay_ky_bb_ban_giao,
    ma_so_thue_cdt=excluded.ma_so_thue_cdt, ngay_hoan_thanh_thuc_te=excluded.ngay_hoan_thanh_thuc_te, tam_ung_ty_le=excluded.tam_ung_ty_le,
    tam_ung_thuc_nhan=excluded.tam_ung_thuc_nhan, ngay_nhan_tam_ung=excluded.ngay_nhan_tam_ung, gia_tri_quyet_toan=excluded.gia_tri_quyet_toan,
    bao_hanh_ty_le=excluded.bao_hanh_ty_le, ngay_bat_dau_bao_hanh=excluded.ngay_bat_dau_bao_hanh, thoi_han_bao_hanh_thang=excluded.thoi_han_bao_hanh_thang,
    bao_hanh_trang_thai=excluded.bao_hanh_trang_thai, bao_hanh_da_hoan_tra=excluded.bao_hanh_da_hoan_tra,
    version=greatest(cong_trinh.version, excluded.version)+1;
  get diagnostics n_ct = row_count;

  insert into vat_tu_mau (id, cong_trinh_id, ten, dvt, khoi_luong_dt, don_gia_dt, created_by, created_at, updated_by, updated_at, version)
  select x.id, x.cong_trinh_id, x.ten, x.dvt, x.khoi_luong_dt, x.don_gia_dt, x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::vat_tu_mau, data->'vat_tu_mau') x
  on conflict (id) do update set ten=excluded.ten, dvt=excluded.dvt, khoi_luong_dt=excluded.khoi_luong_dt,
    don_gia_dt=excluded.don_gia_dt, version=greatest(vat_tu_mau.version, excluded.version)+1;
  get diagnostics n_vt = row_count;

  insert into phieu_nhap_vt (id, client_id, cong_trinh_id, vat_tu_id, ngay, khoi_luong, don_gia, co_hoa_don, ghi_chu, da_xoa,
                             created_by, created_at, updated_by, updated_at, version)
  select x.id, x.client_id, x.cong_trinh_id, x.vat_tu_id, x.ngay, x.khoi_luong, x.don_gia, x.co_hoa_don, x.ghi_chu, x.da_xoa,
         x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::phieu_nhap_vt, data->'phieu_nhap_vt') x
  on conflict (id) do update set vat_tu_id=excluded.vat_tu_id, ngay=excluded.ngay, khoi_luong=excluded.khoi_luong,
    don_gia=excluded.don_gia, co_hoa_don=excluded.co_hoa_don, ghi_chu=excluded.ghi_chu, da_xoa=excluded.da_xoa,
    version=greatest(phieu_nhap_vt.version, excluded.version)+1;
  get diagnostics n_pn = row_count;

  insert into chi_phi (id, client_id, cong_trinh_id, ngay, ten_chi_phi, nhom, so_tien, chung_tu, chi_cho, ghi_chu, da_xoa,
                       created_by, created_at, updated_by, updated_at, version)
  select x.id, x.client_id, x.cong_trinh_id, x.ngay, x.ten_chi_phi, x.nhom, x.so_tien, x.chung_tu, x.chi_cho, x.ghi_chu, x.da_xoa,
         x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::chi_phi, data->'chi_phi') x
  on conflict (id) do update set ngay=excluded.ngay, ten_chi_phi=excluded.ten_chi_phi, nhom=excluded.nhom,
    so_tien=excluded.so_tien, chung_tu=excluded.chung_tu, chi_cho=excluded.chi_cho, ghi_chu=excluded.ghi_chu,
    da_xoa=excluded.da_xoa, version=greatest(chi_phi.version, excluded.version)+1;
  get diagnostics n_cp = row_count;

  insert into phan_quyen (user_id, cong_trinh_id)
  select x.user_id, x.cong_trinh_id from jsonb_populate_recordset(null::phan_quyen, data->'phan_quyen') x
  where exists (select 1 from profiles p where p.id = x.user_id)
  on conflict do nothing;
  get diagnostics n_pq = row_count;

  insert into tep_dinh_kem (id, cong_trinh_id, loai, ban_ghi_id, duong_dan, ten_tep, created_by, created_at)
  select x.id, x.cong_trinh_id, x.loai, x.ban_ghi_id, x.duong_dan, x.ten_tep, x.created_by, x.created_at
  from jsonb_populate_recordset(null::tep_dinh_kem, data->'tep_dinh_kem') x
  on conflict do nothing;
  get diagnostics n_tep = row_count;

  -- danh mục dùng chung (bỏ qua dòng trùng tên với dòng khác id để không vi phạm ràng buộc)
  insert into danh_muc_vat_tu (id, ten, dvt, don_gia, ghi_chu, created_by, created_at, updated_by, updated_at, version)
  select x.id, x.ten, x.dvt, x.don_gia, x.ghi_chu, x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::danh_muc_vat_tu, data->'danh_muc_vat_tu') x
  where not exists (select 1 from danh_muc_vat_tu d where d.ten = x.ten and d.id <> x.id)
  on conflict (id) do update set ten=excluded.ten, dvt=excluded.dvt, don_gia=excluded.don_gia, ghi_chu=excluded.ghi_chu,
    version=greatest(danh_muc_vat_tu.version, excluded.version)+1;
  get diagnostics n_dm = row_count;

  -- hạng mục khối lượng hợp đồng (bỏ qua dòng trùng STT khác id để không vi phạm ràng buộc)
  insert into hang_muc_hop_dong (id, cong_trinh_id, stt, thu_tu, ten, dvt, khoi_luong_hd, don_gia_hd, khoi_luong_hoan_thanh,
                                 created_by, created_at, updated_by, updated_at, version)
  select x.id, x.cong_trinh_id, x.stt, coalesce(x.thu_tu, 0), x.ten, x.dvt, x.khoi_luong_hd, x.don_gia_hd, coalesce(x.khoi_luong_hoan_thanh, 0),
         x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::hang_muc_hop_dong, data->'hang_muc_hop_dong') x
  where not exists (select 1 from hang_muc_hop_dong d where d.cong_trinh_id = x.cong_trinh_id and d.stt = x.stt and d.id <> x.id)
  on conflict (id) do update set stt=excluded.stt, thu_tu=excluded.thu_tu, ten=excluded.ten, dvt=excluded.dvt,
    khoi_luong_hd=excluded.khoi_luong_hd, don_gia_hd=excluded.don_gia_hd, khoi_luong_hoan_thanh=excluded.khoi_luong_hoan_thanh,
    version=greatest(hang_muc_hop_dong.version, excluded.version)+1;
  get diagnostics n_hm = row_count;

  insert into thanh_toan (id, cong_trinh_id, lan, ngay, gia_tri, ghi_chu, created_by, created_at, updated_by, updated_at, version)
  select x.id, x.cong_trinh_id, x.lan, x.ngay, x.gia_tri, coalesce(x.ghi_chu, ''), x.created_by, x.created_at, x.updated_by, x.updated_at, x.version
  from jsonb_populate_recordset(null::thanh_toan, data->'thanh_toan') x
  where not exists (select 1 from thanh_toan d where d.cong_trinh_id = x.cong_trinh_id and d.lan = x.lan and d.id <> x.id)
  on conflict (id) do update set lan=excluded.lan, ngay=excluded.ngay, gia_tri=excluded.gia_tri, ghi_chu=excluded.ghi_chu,
    version=greatest(thanh_toan.version, excluded.version)+1;
  get diagnostics n_tt = row_count;

  return jsonb_build_object('cong_trinh', n_ct, 'vat_tu_mau', n_vt, 'phieu_nhap_vt', n_pn,
                            'chi_phi', n_cp, 'phan_quyen', n_pq, 'tep_dinh_kem', n_tep, 'danh_muc_vat_tu', n_dm, 'hang_muc_hop_dong', n_hm, 'thanh_toan', n_tt);
end $$;
