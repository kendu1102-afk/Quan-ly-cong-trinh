create schema t;
create function t.as_user(u uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claim.sub', u::text, false);
      perform set_config('request.jwt.claim.role','authenticated', false); set role authenticated; end $$;
create function t.as_super() returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claim.sub','', false); perform set_config('request.jwt.claim.role','', false); end $$;
create function t.fails(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then raise notice 'OK   %  (bị chặn: %)', label, left(sqlerrm,60); return; end;
  raise exception 'LỖI: % — lẽ ra phải bị chặn', label;
end $$;
create function t.eq(a anyelement, b anyelement, label text) returns void language plpgsql as $$
begin if a is distinct from b then raise exception 'LỖI: % — nhận % mong đợi %', label, a, b; end if;
      raise notice 'OK   %  (= %)', label, a; end $$;
create function t.cnt(q text) returns bigint language plpgsql as $$
declare n bigint; begin execute q; get diagnostics n = row_count; return n; end $$;
grant usage on schema t to authenticated; grant execute on all functions in schema t to authenticated;

-- 1. Tài khoản: người đầu tiên = Admin
insert into auth.users (id,email) values ('00000000-0000-0000-0000-0000000000a1','admin@x');
insert into auth.users (id,email,raw_user_meta_data) values
 ('00000000-0000-0000-0000-0000000000b1','kt1@x','{"ho_ten":"Kế toán 1"}'),
 ('00000000-0000-0000-0000-0000000000b2','kt2@x','{"ho_ten":"Kế toán 2"}');
select t.eq((select vai_tro from profiles where email='admin@x'),'admin','người đầu tiên là admin');
select t.eq((select vai_tro from profiles where email='kt1@x'),'ketoan','người sau là kế toán');
insert into auth.users (id,email,raw_app_meta_data) values ('00000000-0000-0000-0000-0000000000a2','admin2@x','{"vai_tro":"admin"}');

-- 2. Admin tạo 2 công trình, vật tư mẫu, phân quyền
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into cong_trinh (id,ten,gia_tri_hop_dong,nam,ngay_khoi_cong,ngay_hoan_thanh_dk) values
 ('11111111-0000-0000-0000-000000000001','Cầu A',1000000000,2026,'2026-01-01','2026-12-31'),
 ('11111111-0000-0000-0000-000000000002','Đường B',500000000,2026,'2026-03-01','2026-09-30');
insert into vat_tu_mau (id,cong_trinh_id,ten,dvt,khoi_luong_dt,don_gia_dt) values
 ('22222222-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','Xi măng','tấn',100,1500000),
 ('22222222-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000002','Cát vàng','m3',50,300000);
insert into phan_quyen values ('00000000-0000-0000-0000-0000000000b1','11111111-0000-0000-0000-000000000001'),
                              ('00000000-0000-0000-0000-0000000000b2','11111111-0000-0000-0000-000000000002');
select t.eq((select thanh_tien_dt from vat_tu_mau where ten='Xi măng'), 150000000::numeric, 'thành tiền dự toán = KL×ĐG');

-- 3. Kế toán 1: quyền hạn
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq((select count(*) from cong_trinh),1::bigint,'KT1 chỉ thấy công trình được cấp');
select t.eq(t.cnt($q$update cong_trinh set gia_tri_hop_dong=1$q$),0::bigint,'KT sửa giá trị hợp đồng (0 dòng được sửa)');
select t.eq((select gia_tri_hop_dong from cong_trinh where id='11111111-0000-0000-0000-000000000001'),1000000000::numeric,'giá trị hợp đồng không đổi');
select t.fails($q$insert into cong_trinh(ten) values ('Lén')$q$,'KT tạo công trình');
select t.fails($q$insert into vat_tu_mau(cong_trinh_id,ten,dvt) values ('11111111-0000-0000-0000-000000000001','X','y')$q$,'KT thêm vật tư mẫu');
select t.eq(t.cnt('update vat_tu_mau set khoi_luong_dt=999'),0::bigint,'KT sửa khối lượng dự toán (0 dòng được sửa)');
select t.eq(t.cnt('delete from vat_tu_mau'),0::bigint,'KT xóa vật tư mẫu (0 dòng)');
select t.eq(t.cnt($q$update profiles set vai_tro='admin' where email='kt1@x'$q$),0::bigint,'KT tự nâng quyền (0 dòng được sửa)');
select t.eq(t.cnt('update phan_quyen set cong_trinh_id=cong_trinh_id'),0::bigint,'KT sửa phân quyền (0 dòng)');
select t.eq((select count(*) from nhat_ky),0::bigint,'KT không đọc được nhật ký');

-- 4. Nhập vật tư: Xi măng dự toán 100 tấn
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values
 ('aaaaaaaa-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-01',40,1500000,true),
 ('aaaaaaaa-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-02',60,1400000,false);
select t.eq((select thanh_tien from phieu_nhap_vt where client_id='aaaaaaaa-0000-0000-0000-000000000002'),84000000::numeric,'thành tiền = KL×ĐG');
select t.eq((select created_by from phieu_nhap_vt where client_id='aaaaaaaa-0000-0000-0000-000000000001'),'00000000-0000-0000-0000-0000000000b1'::uuid,'tự ghi người nhập');
select t.eq((select canh_bao from v_tong_hop_vat_tu where ten='Xi măng'),'dat','nhập đủ 100/100 -> cảnh báo ĐẠT');
select t.eq((select kl_con_lai from v_tong_hop_vat_tu where ten='Xi măng'),0::numeric,'còn lại = 0');
select t.fails($q$insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don)
  values ('aaaaaaaa-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-01',1,1,true)$q$,'nhập trùng client_id');
select t.fails($q$insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don)
  values (gen_random_uuid(),'11111111-0000-0000-0000-000000000002','22222222-0000-0000-0000-000000000002','2026-02-01',1,1,true)$q$,'KT1 nhập vào công trình không được cấp');
select t.fails($q$insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don)
  values (gen_random_uuid(),'11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000002','2026-02-01',1,1,true)$q$,'vật tư thuộc công trình khác');
select t.fails($q$insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don)
  values (gen_random_uuid(),'11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-01',1,1,null)$q$,'thiếu tình trạng hóa đơn');
select t.fails($q$insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don)
  values (gen_random_uuid(),'11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-01',-5,1,true)$q$,'khối lượng âm');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values
 ('aaaaaaaa-0000-0000-0000-000000000003','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-000000000001','2026-02-03',10,1500000,true);
select t.eq((select kl_vuot from v_tong_hop_vat_tu where ten='Xi măng'),10::numeric,'nhập thêm 10 -> vượt 10');
select t.eq((select canh_bao from v_canh_bao_vat_tu where ten='Xi măng'),'vuot','có trong danh sách cảnh báo (vượt)');
-- sửa: giảm phiếu 3 xuống 4 -> không vượt
select t.eq(t.cnt($q$update phieu_nhap_vt set khoi_luong=4 where client_id='aaaaaaaa-0000-0000-0000-000000000003'$q$),1::bigint,'KT sửa phiếu của mình');
select t.eq((select kl_vuot from v_tong_hop_vat_tu where ten='Xi măng'),4::numeric,'sửa -> vượt cập nhật còn 4');
-- chống ghi đè: đọc version rồi sửa với version cũ
select t.eq((select version from phieu_nhap_vt where client_id='aaaaaaaa-0000-0000-0000-000000000003'),2,'version tăng sau khi sửa');
select t.eq(t.cnt($q$update phieu_nhap_vt set khoi_luong=7 where client_id='aaaaaaaa-0000-0000-0000-000000000003' and version=1$q$),0::bigint,'sửa với version cũ bị từ chối (chống ghi đè)');
-- xóa mềm -> tổng hợp tự giảm
select t.eq(t.cnt($q$update phieu_nhap_vt set da_xoa=true where client_id='aaaaaaaa-0000-0000-0000-000000000003'$q$),1::bigint,'KT xóa phiếu của mình');
select t.eq((select kl_thuc_te from v_tong_hop_vat_tu where ten='Xi măng'),100::numeric,'xóa -> thực tế còn 100');
select t.eq((select canh_bao from v_tong_hop_vat_tu where ten='Xi măng'),'dat','xóa -> cảnh báo về ĐẠT');
select t.eq(t.cnt('delete from phieu_nhap_vt'),0::bigint,'KT xóa vĩnh viễn (0 dòng)');
select t.eq((select gia_tri_co_hd from v_tong_hop_vat_tu where ten='Xi măng'),60000000::numeric,'giá trị có hóa đơn');
select t.eq((select gia_tri_khong_hd from v_tong_hop_vat_tu where ten='Xi măng'),84000000::numeric,'giá trị không hóa đơn');
select t.eq((select kl_co_hd from v_tong_hop_vat_tu where ten='Xi măng'),40::numeric,'KL có hóa đơn');
select t.eq((select kl_khong_hd from v_tong_hop_vat_tu where ten='Xi măng'),60::numeric,'KL không hóa đơn');

-- 5. Chi phí đủ 3 loại chứng từ
insert into chi_phi (client_id,cong_trinh_id,ngay,ten_chi_phi,nhom,so_tien,chung_tu,chi_cho) values
 ('bbbbbbbb-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','2026-02-05','Thuê máy','Máy',10000000,'co_hoa_don','Ông X'),
 ('bbbbbbbb-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000001','2026-02-06','Nhân công','Nhân công',5000000,'hdkv','Ông Y'),
 ('bbbbbbbb-0000-0000-0000-000000000003','11111111-0000-0000-0000-000000000001','2026-03-07','Chi khác','',2000000,'khong_chung_tu','Ông X');
select t.fails($q$insert into chi_phi (client_id,cong_trinh_id,ngay,ten_chi_phi,so_tien,chung_tu) values (gen_random_uuid(),'11111111-0000-0000-0000-000000000001','2026-01-01','a',1,'khac')$q$,'loại chứng từ không hợp lệ');
select t.eq((select tong from v_chi_phi_theo_thang where thang='2026-02'),15000000::numeric,'chi phí tháng 2');
select t.eq((select tong from v_chi_phi_theo_thang where thang='2026-03'),2000000::numeric,'chi phí tháng 3');
select t.eq((select tong from v_chi_phi_theo_nguoi_nhan where chi_cho='Ông X'),12000000::numeric,'chi theo người nhận');
select t.eq((select tong from v_chi_phi_theo_nhom where nhom='(Chưa phân nhóm)'),2000000::numeric,'nhóm để trống');

-- 6. Tổng quan
select t.eq((select cp_tong from v_tong_quan_cong_trinh where ten='Cầu A'),17000000::numeric,'tổng chi phí');
select t.eq((select cp_hdkv from v_tong_quan_cong_trinh where ten='Cầu A'),5000000::numeric,'chi phí HĐKV');
select t.eq((select vt_tong from v_tong_quan_cong_trinh where ten='Cầu A'),144000000::numeric,'tổng vật tư');
select t.eq((select chenh_lech from v_tong_quan_cong_trinh where ten='Cầu A'),(1000000000-144000000-17000000)::numeric,'chênh lệch = HĐ − VT − CP');

-- 7. Kế toán 2 không đụng được dữ liệu KT1 và công trình khác
select t.as_user('00000000-0000-0000-0000-0000000000b2');
select t.eq((select count(*) from phieu_nhap_vt),0::bigint,'KT2 không thấy phiếu công trình khác');
select t.eq((select count(*) from chi_phi),0::bigint,'KT2 không thấy chi phí công trình khác');
select t.eq(t.cnt('update chi_phi set so_tien=1'),0::bigint,'KT2 không sửa được chi phí công trình khác');
-- cấp thêm quyền để thử "người khác nhập"
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into phan_quyen values ('00000000-0000-0000-0000-0000000000b2','11111111-0000-0000-0000-000000000001');
select t.as_user('00000000-0000-0000-0000-0000000000b2');
select t.eq((select count(*) from chi_phi),3::bigint,'KT2 thấy chi phí sau khi được cấp quyền');
select t.eq(t.cnt('update chi_phi set so_tien=1'),0::bigint,'KT2 không sửa được bản ghi của KT1');
select t.eq(t.cnt('update chi_phi set da_xoa=true'),0::bigint,'KT2 không xóa được bản ghi của KT1');
select t.eq(t.cnt('update phieu_nhap_vt set khoi_luong=1'),0::bigint,'KT2 không sửa được phiếu của KT1');

-- 8. Nhật ký + Admin
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.eq((select count(*) > 10 from nhat_ky),true,'Admin đọc được nhật ký');
select t.eq((select count(*) from nhat_ky where hanh_dong='XOA' and bang='phieu_nhap_vt' and user_id='00000000-0000-0000-0000-0000000000b1'),1::bigint,'nhật ký ghi đúng người xóa');
select t.eq((select count(*) from phieu_nhap_vt where da_xoa),1::bigint,'Admin thấy cả phiếu đã xóa');
select t.eq(t.cnt($q$update phieu_nhap_vt set da_xoa=false where client_id='aaaaaaaa-0000-0000-0000-000000000003'$q$),1::bigint,'Admin khôi phục phiếu đã xóa');
select t.eq(t.cnt($q$update phieu_nhap_vt set da_xoa=true where client_id='aaaaaaaa-0000-0000-0000-000000000003'$q$),1::bigint,'Admin xóa lại');
select t.eq(t.cnt($q$update cong_trinh set gia_tri_hop_dong=1200000000 where ten='Cầu A'$q$),1::bigint,'Admin sửa giá trị hợp đồng');
select t.eq((select chenh_lech from v_tong_quan_cong_trinh where ten='Cầu A'),(1200000000-144000000-17000000)::numeric,'báo cáo tự cập nhật theo hợp đồng mới');
select t.eq(t.cnt($q$update profiles set bi_khoa=true where email='kt2@x'$q$),1::bigint,'Admin khóa tài khoản');
select t.as_user('00000000-0000-0000-0000-0000000000b2');
select t.eq((select count(*) from cong_trinh),0::bigint,'tài khoản bị khóa không xem được gì');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.eq(t.cnt($q$update profiles set bi_khoa=false where email='kt2@x'$q$),1::bigint,'Admin mở khóa');

-- 9. Admin cuối cùng
select t.eq(t.cnt($q$update profiles set vai_tro='ketoan' where email='admin2@x'$q$),1::bigint,'hạ admin2 khi còn admin1');
select t.fails($q$update profiles set vai_tro='ketoan' where email='admin@x'$q$,'hạ Admin cuối cùng');

-- 9b. Danh mục vật tư mẫu dùng chung
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into danh_muc_vat_tu (ten,dvt,don_gia) values ('Xi măng PC40','tấn',1500000),('Thép phi 10','kg',18000);
select t.eq((select count(*) from danh_muc_vat_tu),2::bigint,'Admin thêm 2 vật tư vào danh mục chung');
select t.fails($q$insert into danh_muc_vat_tu (ten,dvt) values ('Xi măng PC40','tấn')$q$,'trùng tên trong danh mục');
select t.fails($q$insert into danh_muc_vat_tu (ten,dvt,don_gia) values ('Âm','kg',-1)$q$,'đơn giá âm');
select t.eq(t.cnt($q$update danh_muc_vat_tu set don_gia=19000 where ten='Thép phi 10'$q$),1::bigint,'Admin sửa đơn giá tham khảo');
select t.eq((select version from danh_muc_vat_tu where ten='Thép phi 10'),2,'danh mục có số phiên bản');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq((select count(*) from danh_muc_vat_tu),2::bigint,'Kế toán xem được danh mục chung');
select t.fails($q$insert into danh_muc_vat_tu (ten,dvt) values ('Lén','kg')$q$,'Kế toán thêm vào danh mục');
select t.eq(t.cnt('update danh_muc_vat_tu set don_gia=1'),0::bigint,'Kế toán sửa danh mục (0 dòng)');
select t.eq(t.cnt('delete from danh_muc_vat_tu'),0::bigint,'Kế toán xóa danh mục (0 dòng)');
select t.as_super();
select t.eq(has_table_privilege('anon','public.danh_muc_vat_tu','select'),false,'người chưa đăng nhập không đọc được danh mục');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.eq((select count(*) from nhat_ky where bang='danh_muc_vat_tu'),3::bigint,'nhật ký ghi thao tác trên danh mục');

-- 10. Sao lưu / phục hồi
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.fails('select xuat_sao_luu()','KT sao lưu');
select t.fails($q$select phuc_hoi_sao_luu('{"phien_ban":1}')$q$,'KT phục hồi');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
create temp table bk as select xuat_sao_luu() as j;
grant all on bk to authenticated;
select t.eq(jsonb_array_length((select j->'phieu_nhap_vt' from bk)),3,'sao lưu có 3 phiếu');
select t.as_super();
-- mô phỏng sự cố: mất dữ liệu
delete from chi_phi; delete from phieu_nhap_vt; delete from danh_muc_vat_tu;
select t.eq((select count(*) from phieu_nhap_vt),0::bigint,'sự cố: mất phiếu');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select phuc_hoi_sao_luu((select j from bk));
select t.eq((select count(*) from phieu_nhap_vt),3::bigint,'phục hồi 3 phiếu');
select t.eq((select count(*) from chi_phi),3::bigint,'phục hồi 3 khoản chi');
select t.eq((select count(*) from danh_muc_vat_tu),2::bigint,'phục hồi danh mục vật tư chung');
select t.eq((select kl_thuc_te from v_tong_hop_vat_tu where ten='Xi măng'),100::numeric,'số tổng hợp đúng sau phục hồi');
select t.eq((select created_by from phieu_nhap_vt where client_id='aaaaaaaa-0000-0000-0000-000000000001'),'00000000-0000-0000-0000-0000000000b1'::uuid,'giữ nguyên người nhập gốc');
select phuc_hoi_sao_luu((select j from bk));
select t.eq((select count(*) from phieu_nhap_vt),3::bigint,'phục hồi lần 2 không nhân đôi dữ liệu');
select t.as_super();
select t.eq(has_function_privilege('anon','public.xuat_sao_luu()','execute'),false,'người chưa đăng nhập không gọi được sao lưu');
select t.eq(has_table_privilege('anon','public.chi_phi','select'),false,'người chưa đăng nhập không đọc được bảng');

-- ===== 11. Thông báo đẩy (hàng đợi + gọi máy chủ) =====
create function t.as_anon() returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claim.sub','', false); perform set_config('request.jwt.claim.role','anon', false); set role anon; end $$;
grant execute on function t.as_anon() to anon; grant usage on schema t to anon;
select t.as_super();
insert into cau_hinh_bi_mat (khoa, gia_tri) values ('url_day_thong_bao','https://x.supabase.co/functions/v1/hyper-action'),('khoa_anon','ANON-KEY')
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
delete from thong_bao_day; delete from canh_bao_trang_thai; delete from net.goi;
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into vat_tu_mau (id,cong_trinh_id,ten,dvt,khoi_luong_dt,don_gia_dt) values ('22222222-0000-0000-0000-0000000000f1','11111111-0000-0000-0000-000000000001','Gạch','viên',10,1000);
select t.as_user('00000000-0000-0000-0000-0000000000b1');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values ('cccccccc-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-0000000000f1','2026-05-01',6,1000,true);
select t.as_super(); select t.eq((select count(*) from thong_bao_day),0::bigint,'push: nhập 6/10 chưa đạt → chưa báo');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values ('cccccccc-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-0000000000f1','2026-05-02',4,1000,true);
select t.as_super();
select t.eq((select count(*) from thong_bao_day),1::bigint,'push: nhập đủ 10/10 → có 1 thông báo ĐẠT');
select t.eq((select tieu_de from thong_bao_day order by id desc limit 1),'Vật tư ĐÃ ĐẠT dự toán','push: tiêu đề thông báo ĐẠT');
select t.eq((select count(*) from net.goi),1::bigint,'push: đã gọi máy chủ gửi thông báo 1 lần');
select t.eq((select headers->>'x-ma-day' from net.goi limit 1),(select gia_tri from cau_hinh_bi_mat where khoa='ma_day_thong_bao'),'push: gửi kèm mã bí mật đúng');
select t.eq((select (body->>'id')::bigint from net.goi limit 1),(select id from thong_bao_day order by id desc limit 1),'push: nội dung gửi kèm mã thông báo');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
update phieu_nhap_vt set ghi_chu='sửa ghi chú' where client_id='cccccccc-0000-0000-0000-000000000002';
select t.as_super(); select t.eq((select count(*) from thong_bao_day),1::bigint,'push: sửa ghi chú, tình trạng không đổi → không báo lại');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values ('cccccccc-0000-0000-0000-000000000003','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-0000000000f1','2026-05-03',2,1000,true);
select t.as_super();
select t.eq((select count(*) from thong_bao_day),2::bigint,'push: vượt 12/10 → thông báo VƯỢT');
select t.eq((select tieu_de from thong_bao_day order by id desc limit 1),'Vật tư VƯỢT dự toán','push: tiêu đề VƯỢT');
select t.eq((select noi_dung like '%VƯỢT 2 viên%' from thong_bao_day order by id desc limit 1),true,'push: nội dung ghi rõ vượt 2 viên');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values ('cccccccc-0000-0000-0000-000000000004','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-0000000000f1','2026-05-04',1,1000,true);
select t.as_super(); select t.eq((select count(*) from thong_bao_day),3::bigint,'push: vượt thêm (13/10) → báo tiếp');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
update phieu_nhap_vt set da_xoa=true where client_id='cccccccc-0000-0000-0000-000000000004';
select t.as_super(); select t.eq((select count(*) from thong_bao_day),3::bigint,'push: xóa bớt làm giảm → không báo lại');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
update phieu_nhap_vt set da_xoa=true where client_id in ('cccccccc-0000-0000-0000-000000000003','cccccccc-0000-0000-0000-000000000002');
select t.as_super(); select t.eq((select count(*) from canh_bao_trang_thai where vat_tu_id='22222222-0000-0000-0000-0000000000f1'),0::bigint,'push: về dưới dự toán → xóa mốc cảnh báo');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
insert into phieu_nhap_vt (client_id,cong_trinh_id,vat_tu_id,ngay,khoi_luong,don_gia,co_hoa_don) values ('cccccccc-0000-0000-0000-000000000005','11111111-0000-0000-0000-000000000001','22222222-0000-0000-0000-0000000000f1','2026-05-05',4,1000,true);
select t.as_super(); select t.eq((select count(*) from thong_bao_day),4::bigint,'push: đạt lại dự toán lần nữa → báo lại');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.fails('select * from cau_hinh_bi_mat','KT đọc kho cấu hình bí mật');
select t.fails('select * from thong_bao_day','KT đọc hàng đợi thông báo');
select t.fails('select * from canh_bao_trang_thai','KT đọc trạng thái cảnh báo');
-- đăng ký thiết bị
select t.as_user('00000000-0000-0000-0000-0000000000b1'); select dang_ky_thiet_bi('https://push.example/abc','P256','AUTH','Điện thoại KT1');
select t.eq((select count(*) from thiet_bi_nhan_tin),1::bigint,'đăng ký thiết bị nhận thông báo');
select t.as_user('00000000-0000-0000-0000-0000000000b2'); select t.eq((select count(*) from thiet_bi_nhan_tin),0::bigint,'KT2 không thấy thiết bị của KT1');
select dang_ky_thiet_bi('https://push.example/abc','P256B','AUTHB','Máy dùng chung');   -- cùng máy đổi tài khoản
select t.eq((select count(*) from thiet_bi_nhan_tin),1::bigint,'cùng một máy đổi tài khoản: chỉ còn 1 bản ghi (của người mới)');
select t.as_user('00000000-0000-0000-0000-0000000000b1'); select t.eq((select count(*) from thiet_bi_nhan_tin),0::bigint,'KT1 không còn nhận trên máy đó');
select huy_dang_ky_thiet_bi('https://push.example/abc');
select t.as_super(); select t.eq((select count(*) from thiet_bi_nhan_tin),1::bigint,'KT1 không hủy được thiết bị của người khác');
select t.as_anon(); select t.fails($q$select dang_ky_thiet_bi('x','y','z')$q$,'người chưa đăng nhập đăng ký thiết bị');

-- ===== 12. Sao lưu tự động =====
select t.as_super(); delete from sao_luu_tu_dong;
select t.eq((select chay_sao_luu_tu_dong()->>'ket_qua'),'da_luu','sao lưu tự động lần 1 (chạy như tác vụ định kỳ)');
select t.eq((select chay_sao_luu_tu_dong()->>'ket_qua'),'khong_doi','dữ liệu không đổi → không tạo bản trùng');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into chi_phi (client_id,cong_trinh_id,ngay,ten_chi_phi,so_tien,chung_tu) values ('dddddddd-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','2026-06-01','Chi mới',1000,'hdkv');
select t.eq((select chay_sao_luu_tu_dong()->>'ket_qua'),'da_luu','có thay đổi → tạo bản sao lưu mới');
select t.eq((select count(*) from sao_luu_tu_dong),2::bigint,'có 2 bản sao lưu tự động');
select t.eq((select (tom_tat->>'chi_phi')::int from sao_luu_tu_dong order by id desc limit 1),4,'tóm tắt ghi đúng số khoản chi');
select t.eq((select lay_sao_luu_tu_dong((select max(id) from sao_luu_tu_dong))->>'phien_ban'),'1','Admin lấy được dữ liệu bản sao lưu');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq((select count(*) from sao_luu_tu_dong),0::bigint,'KT không thấy danh sách sao lưu');
select t.fails('select du_lieu from sao_luu_tu_dong','KT đọc nội dung sao lưu');
select t.fails('select lay_sao_luu_tu_dong(1)','KT lấy dữ liệu sao lưu');
select t.fails('select chay_sao_luu_tu_dong()','KT chạy sao lưu');
select t.fails('select xem_ma_sao_luu()','KT xem mã sao lưu ngoài');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into chi_phi (client_id,cong_trinh_id,ngay,ten_chi_phi,so_tien,chung_tu) values ('dddddddd-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000001','2026-06-02','Chi mới 2',1000,'hdkv');
select chay_sao_luu_tu_dong(1);
select t.eq((select count(*) from sao_luu_tu_dong),1::bigint,'giữ đúng số bản theo cấu hình (giữ 1 bản mới nhất)');
-- sao lưu ngoài bằng mã bí mật
select t.as_anon();
select t.fails($q$select lay_sao_luu_ngoai('sai-ma')$q$,'lấy sao lưu ngoài với mã sai');
select t.fails($q$select lay_sao_luu_ngoai(null)$q$,'lấy sao lưu ngoài không có mã');
select t.as_super(); create temp table ma as select gia_tri from cau_hinh_bi_mat where khoa='ma_sao_luu'; grant all on ma to anon;
select t.as_anon();
select t.eq((select lay_sao_luu_ngoai((select gia_tri from ma))->>'phien_ban'),'1','lấy sao lưu ngoài với mã đúng (cho lịch GitHub)');
select t.eq(has_function_privilege('anon','public.tao_du_lieu_sao_luu()','execute'),false,'hàm tạo dữ liệu nội bộ không gọi trực tiếp được');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.eq(length(xem_ma_sao_luu())>=32,true,'Admin xem được mã sao lưu ngoài');
create temp table ma2 as select xem_ma_sao_luu() as m; select doi_ma_sao_luu();
select t.eq((select xem_ma_sao_luu()) <> (select m from ma2),true,'đổi mã sao lưu ngoài');
-- phục hồi không phát sinh thông báo giả
select t.as_super(); create temp table dem as select count(*) as n from thong_bao_day; grant all on dem to authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000a1'); select phuc_hoi_sao_luu(lay_sao_luu_tu_dong((select max(id) from sao_luu_tu_dong)));
select t.as_super(); select t.eq((select count(*) from thong_bao_day),(select n from dem),'phục hồi dữ liệu không sinh thông báo đẩy giả');

-- ===== 13. Thông tin hợp đồng của công trình =====
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.eq(t.cnt($q$update cong_trinh set so_hop_dong='12/2026/HĐ-XD', ngay_ky_hop_dong='2025-12-20', tien_do='365 ngày', ngay_ky_bb_ban_giao='2026-12-30' where ten='Cầu A'$q$),1::bigint,'Admin nhập số HĐ, ngày ký, tiến độ, ngày ký biên bản bàn giao');
select t.eq((select so_hop_dong from v_tong_quan_cong_trinh where ten='Cầu A'),'12/2026/HĐ-XD','bảng tổng quan có số hợp đồng');
select t.eq((select ngay_ky_bb_ban_giao::text from v_tong_quan_cong_trinh where ten='Cầu A'),'2026-12-30','bảng tổng quan có ngày ký biên bản bàn giao');
select t.eq((select tien_do from cong_trinh where ten='Đường B'),'','công trình chưa nhập: tiến độ mặc định rỗng (không null)');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq(t.cnt($q$update cong_trinh set so_hop_dong='SỬA TRỘM', tien_do='x' where ten='Cầu A'$q$),0::bigint,'Kế toán không sửa được thông tin hợp đồng');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
create temp table bk2 as select xuat_sao_luu() as j; grant all on bk2 to authenticated;
select t.eq((select j->'cong_trinh'->0->>'so_hop_dong' is not null from bk2),true,'sao lưu có cột số hợp đồng');
update cong_trinh set so_hop_dong='', tien_do='', ngay_ky_bb_ban_giao=null where ten='Cầu A';
select phuc_hoi_sao_luu((select j from bk2));
select t.eq((select so_hop_dong from cong_trinh where ten='Cầu A'),'12/2026/HĐ-XD','phục hồi khôi phục lại số hợp đồng');
select t.eq((select ngay_ky_bb_ban_giao::text from cong_trinh where ten='Cầu A'),'2026-12-30','phục hồi khôi phục lại ngày ký biên bản bàn giao');
-- tệp sao lưu CŨ (chưa có 4 cột mới) vẫn phục hồi được
select phuc_hoi_sao_luu((select jsonb_set(j,'{cong_trinh}',(select jsonb_agg(e - 'so_hop_dong' - 'ngay_ky_hop_dong' - 'tien_do' - 'ngay_ky_bb_ban_giao') from jsonb_array_elements(j->'cong_trinh') e)) from bk2));
select t.eq((select count(*) from cong_trinh),2::bigint,'phục hồi tệp sao lưu cũ không lỗi, không mất công trình');
select t.eq((select so_hop_dong is not null and tien_do is not null from cong_trinh where ten='Cầu A'),true,'tệp cũ: cột chữ mới không bị null');

-- ===== 14. Khối lượng hợp đồng, khối lượng hoàn thành, thanh toán =====
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into hang_muc_hop_dong (id,cong_trinh_id,stt,thu_tu,ten,dvt,khoi_luong_hd,don_gia_hd) values
 ('33333333-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','1',1,'Đào đất','m3',1000,50000),
 ('33333333-0000-0000-0000-000000000002','11111111-0000-0000-0000-000000000001','2',2,'Bê tông','m3',200,2000000),
 ('33333333-0000-0000-0000-000000000003','11111111-0000-0000-0000-000000000002','1',1,'Rải thảm','m2',500,100000);
select t.eq((select thanh_tien_hd from hang_muc_hop_dong where ten='Bê tông')::numeric,400000000::numeric,'hạng mục: thành tiền hợp đồng = KL × đơn giá');
select t.eq((select gia_tri_hang_muc from v_tien_do_thuc_hien where cong_trinh_id='11111111-0000-0000-0000-000000000001')::numeric,450000000::numeric,'tổng giá trị các hạng mục hợp đồng');
select t.eq((select gia_tri_thuc_hien from v_tien_do_thuc_hien where cong_trinh_id='11111111-0000-0000-0000-000000000001')::numeric,0::numeric,'chưa hoàn thành gì → giá trị thực hiện 0');
select t.fails($q$insert into hang_muc_hop_dong (cong_trinh_id,stt,ten,dvt,khoi_luong_hd) values ('11111111-0000-0000-0000-000000000001','1','Trùng STT','m3',1)$q$,'trùng STT trong cùng công trình');
select t.fails($q$insert into hang_muc_hop_dong (cong_trinh_id,stt,ten,dvt,khoi_luong_hd) values ('11111111-0000-0000-0000-000000000001','9','Khối lượng 0','m3',0)$q$,'khối lượng hợp đồng bằng 0');
-- kế toán 1 (chỉ công trình 1)
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq((select count(*) from hang_muc_hop_dong),2::bigint,'KT1 chỉ thấy hạng mục của công trình được cấp');
select t.fails($q$insert into hang_muc_hop_dong (cong_trinh_id,stt,ten,dvt,khoi_luong_hd) values ('11111111-0000-0000-0000-000000000001','5','Lén','m3',1)$q$,'KT thêm hạng mục hợp đồng');
select t.eq(t.cnt($q$update hang_muc_hop_dong set khoi_luong_hd=1$q$),0::bigint,'KT sửa khối lượng hợp đồng (0 dòng)');
select t.eq(t.cnt($q$update hang_muc_hop_dong set khoi_luong_hoan_thanh=1$q$),0::bigint,'KT sửa trực tiếp khối lượng hoàn thành trên bảng (0 dòng, phải đi qua hàm)');
select t.eq(t.cnt('delete from hang_muc_hop_dong'),0::bigint,'KT xóa hạng mục (0 dòng)');
select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', 400);
select t.eq((select khoi_luong_hoan_thanh from hang_muc_hop_dong where ten='Đào đất')::numeric,400::numeric,'KT cập nhật khối lượng hoàn thành 400/1000 qua hàm');
select t.eq((select version from hang_muc_hop_dong where ten='Đào đất'),2,'số phiên bản tăng');
select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000002', 200);   -- 100%
select t.eq((select gia_tri_thuc_hien from v_tien_do_thuc_hien where cong_trinh_id='11111111-0000-0000-0000-000000000001')::numeric,(400*50000+200*2000000)::numeric,'giá trị đã thực hiện = Σ KL hoàn thành × đơn giá');
select t.eq((select so_hoan_thanh from v_tien_do_thuc_hien where cong_trinh_id='11111111-0000-0000-0000-000000000001'),1::bigint,'đếm hạng mục đã hoàn thành 100%');
select t.fails($q$select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', 1000.001)$q$,'hoàn thành vượt khối lượng hợp đồng');
select t.fails($q$select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', -1)$q$,'khối lượng hoàn thành âm');
select t.fails($q$select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000003', 10)$q$,'KT cập nhật hạng mục của công trình KHÔNG được cấp');
select t.fails($q$select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', 500, 1)$q$,'chống ghi đè: dùng số phiên bản cũ');
select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', 500, 2);
select t.eq((select khoi_luong_hoan_thanh from hang_muc_hop_dong where ten='Đào đất')::numeric,500::numeric,'cập nhật đúng số phiên bản hiện tại thì thành công');
select t.as_anon(); select t.fails($q$select cap_nhat_khoi_luong_hoan_thanh('33333333-0000-0000-0000-000000000001', 1)$q$,'người chưa đăng nhập cập nhật khối lượng');
select t.as_super();
select t.eq((select count(*) from nhat_ky where bang='hang_muc_hop_dong' and hanh_dong='SUA' and user_id='00000000-0000-0000-0000-0000000000b1'),3::bigint,'nhật ký ghi đúng người cập nhật khối lượng hoàn thành');
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.fails($q$update hang_muc_hop_dong set khoi_luong_hd=300 where ten='Đào đất'$q$,'Admin hạ khối lượng hợp đồng thấp hơn khối lượng đã hoàn thành');
select t.eq(t.cnt($q$update hang_muc_hop_dong set khoi_luong_hd=1200 where ten='Đào đất'$q$),1::bigint,'Admin tăng khối lượng hợp đồng (phát sinh)');
select t.eq((select count(*) from hang_muc_hop_dong where ten='Đào đất' and khoi_luong_hoan_thanh=500),1::bigint,'tăng khối lượng hợp đồng không làm mất khối lượng đã hoàn thành');
-- thanh toán
select t.as_user('00000000-0000-0000-0000-0000000000a1');
insert into thanh_toan (cong_trinh_id,lan,ngay,gia_tri) values ('11111111-0000-0000-0000-000000000001',1,'2026-03-01',300000000),('11111111-0000-0000-0000-000000000001',2,'2026-06-01',200000000);
select t.eq((select tong_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,500000000::numeric,'tổng đã thanh toán = 300tr + 200tr');
select t.eq((select chua_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,((select gia_tri_hop_dong from cong_trinh where ten='Cầu A') - 500000000)::numeric,'chưa thanh toán = giá trị hợp đồng − tổng đã thanh toán (tự động)');
select t.eq((select chua_thanh_toan from v_tong_quan_cong_trinh where ten='Đường B')::numeric,(select gia_tri_hop_dong from cong_trinh where ten='Đường B')::numeric,'công trình chưa thanh toán lần nào: chưa thanh toán = toàn bộ hợp đồng');
select t.fails($q$insert into thanh_toan (cong_trinh_id,lan,gia_tri) values ('11111111-0000-0000-0000-000000000001',1,1)$q$,'trùng số lần thanh toán');
select t.fails($q$insert into thanh_toan (cong_trinh_id,lan,gia_tri) values ('11111111-0000-0000-0000-000000000001',9,0)$q$,'số tiền thanh toán bằng 0');
select t.fails($q$insert into thanh_toan (cong_trinh_id,lan,gia_tri) values ('11111111-0000-0000-0000-000000000001',9,-5)$q$,'số tiền thanh toán âm');
select t.eq(t.cnt($q$update thanh_toan set gia_tri=250000000 where lan=2 and cong_trinh_id='11111111-0000-0000-0000-000000000001'$q$),1::bigint,'Admin sửa số tiền một lần thanh toán');
select t.eq((select tong_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,550000000::numeric,'tổng thanh toán tự cập nhật sau khi sửa');
insert into thanh_toan (cong_trinh_id,lan,gia_tri) values ('11111111-0000-0000-0000-000000000001',3,900000000);
select t.eq((select chua_thanh_toan < 0 from v_tong_quan_cong_trinh where ten='Cầu A'),true,'thanh toán vượt hợp đồng: số chưa thanh toán âm (được phép, hiển thị cảnh báo)');
select t.eq(t.cnt($q$delete from thanh_toan where lan=3 and cong_trinh_id='11111111-0000-0000-0000-000000000001'$q$),1::bigint,'Admin xóa một lần thanh toán');
select t.eq((select tong_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,550000000::numeric,'tổng thanh toán tự cập nhật sau khi xóa');
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq((select count(*) from thanh_toan),2::bigint,'KT xem được thanh toán của công trình được cấp');
select t.fails($q$insert into thanh_toan (cong_trinh_id,lan,gia_tri) values ('11111111-0000-0000-0000-000000000001',7,1)$q$,'KT thêm lần thanh toán');
select t.eq(t.cnt('update thanh_toan set gia_tri=1'),0::bigint,'KT sửa thanh toán (0 dòng)');
select t.eq(t.cnt('delete from thanh_toan'),0::bigint,'KT xóa thanh toán (0 dòng)');
-- sao lưu và phục hồi gồm cả hai bảng mới
select t.as_user('00000000-0000-0000-0000-0000000000a1');
create temp table bk3 as select xuat_sao_luu() as j; grant all on bk3 to authenticated;
select t.eq(jsonb_array_length((select j->'hang_muc_hop_dong' from bk3)),3,'sao lưu có 3 hạng mục hợp đồng');
select t.eq(jsonb_array_length((select j->'thanh_toan' from bk3)),2,'sao lưu có 2 lần thanh toán');
select t.as_super(); delete from hang_muc_hop_dong; delete from thanh_toan;
select t.eq((select count(*) from hang_muc_hop_dong),0::bigint,'giả lập sự cố: mất hạng mục và thanh toán');
select t.as_user('00000000-0000-0000-0000-0000000000a1'); select phuc_hoi_sao_luu((select j from bk3));
select t.eq((select count(*) from hang_muc_hop_dong),3::bigint,'phục hồi đủ 3 hạng mục');
select t.eq((select count(*) from thanh_toan),2::bigint,'phục hồi đủ 2 lần thanh toán');
select t.eq((select khoi_luong_hoan_thanh from hang_muc_hop_dong where ten='Bê tông')::numeric,200::numeric,'phục hồi giữ nguyên khối lượng đã hoàn thành');
select t.eq((select tong_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,550000000::numeric,'phục hồi: tổng thanh toán đúng');
select phuc_hoi_sao_luu((select j from bk3));
select t.eq((select count(*) from hang_muc_hop_dong),3::bigint,'phục hồi lần 2 không nhân đôi hạng mục');

-- ===== 15. Kế toán GĐ1: hợp đồng mở rộng, tạm ứng, bàn giao, bảo hành, 5 trạng thái =====
select t.as_user('00000000-0000-0000-0000-0000000000a1');
update cong_trinh set gia_tri_hop_dong=2000000000, ma_so_thue_cdt='0101234567-001', tam_ung_ty_le=15, tam_ung_thuc_nhan=300000000, ngay_nhan_tam_ung='2026-01-15',
  ngay_ky_bb_ban_giao='2026-01-31', bao_hanh_ty_le=5, thoi_han_bao_hanh_thang=1, ngay_bat_dau_bao_hanh=null, bao_hanh_da_hoan_tra=0, gia_tri_quyet_toan=null where ten='Cầu A';
select t.eq((select tam_ung_theo_hd from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,300000000::numeric,'tạm ứng theo hợp đồng = 15% × 2 tỷ (tự tính)');
select t.eq((select bao_hanh_tien from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,100000000::numeric,'tiền bảo hành = 5% × 2 tỷ (tự tính)');
select t.eq((select bao_hanh_giu_lai from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,100000000::numeric,'tiền đang giữ lại bảo hành = tiền bảo hành − đã hoàn trả');
select t.eq((select ngay_bat_dau_bao_hanh::text from v_tong_quan_cong_trinh where ten='Cầu A'),'2026-01-31','chưa nhập ngày bắt đầu bảo hành → lấy ngày ký biên bản nghiệm thu bàn giao');
select t.eq((select ngay_ket_thuc_bao_hanh::text from v_tong_quan_cong_trinh where ten='Cầu A'),'2026-02-28','ngày hết bảo hành 31/01 + 1 tháng = 28/02 (cuối tháng)');
select t.eq((select tong_da_nhan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,(300000000+550000000)::numeric,'tổng đã nhận = tạm ứng thực nhận + các lần thanh toán');
select t.eq((select chua_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,(2000000000-300000000-550000000)::numeric,'chưa thanh toán = hợp đồng − tạm ứng − thanh toán');
update cong_trinh set gia_tri_quyet_toan=1900000000 where ten='Cầu A';
select t.eq((select chua_thanh_toan from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,(1900000000-850000000)::numeric,'có giá trị quyết toán → chưa thanh toán tính theo quyết toán');
update cong_trinh set gia_tri_hop_dong=2200000000 where ten='Cầu A';
select t.eq((select tam_ung_theo_hd||'|'||bao_hanh_tien from v_tong_quan_cong_trinh where ten='Cầu A'),'330000000|110000000','sửa giá trị hợp đồng → tạm ứng, bảo hành tự tính lại');
select t.eq((select count(*)||'|'||sum(gia_tri) from thanh_toan where cong_trinh_id='11111111-0000-0000-0000-000000000001'),'2|550000000','sửa giá trị hợp đồng KHÔNG làm mất dữ liệu thanh toán thực tế');
select t.eq((select tam_ung_thuc_nhan from cong_trinh where ten='Cầu A')::numeric,300000000::numeric,'tạm ứng thực nhận giữ nguyên khi sửa hợp đồng');
update cong_trinh set bao_hanh_da_hoan_tra=30000000 where ten='Cầu A';
select t.eq((select bao_hanh_giu_lai from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,80000000::numeric,'hoàn trả 30tr → còn giữ 80tr');
update cong_trinh set bao_hanh_da_hoan_tra=200000000 where ten='Cầu A';
select t.eq((select bao_hanh_giu_lai from v_tong_quan_cong_trinh where ten='Cầu A')::numeric,0::numeric,'hoàn trả nhiều hơn → số giữ lại không âm');
update cong_trinh set ngay_bat_dau_bao_hanh='2028-02-29', thoi_han_bao_hanh_thang=12, bao_hanh_da_hoan_tra=0 where ten='Cầu A';
select t.eq((select ngay_ket_thuc_bao_hanh::text from v_tong_quan_cong_trinh where ten='Cầu A'),'2029-02-28','29/02 năm nhuận + 12 tháng = 28/02 năm sau');
select t.eq((select ngay_ket_thuc_bao_hanh is null from v_tong_quan_cong_trinh where ten='Đường B'),true,'chưa có ngày bàn giao/thời hạn → chưa có ngày hết bảo hành');
-- ràng buộc
select t.fails($q$update cong_trinh set tam_ung_ty_le=101 where ten='Cầu A'$q$,'tỷ lệ tạm ứng > 100%');
select t.fails($q$update cong_trinh set tam_ung_ty_le=-1 where ten='Cầu A'$q$,'tỷ lệ tạm ứng âm');
select t.fails($q$update cong_trinh set bao_hanh_ty_le=150 where ten='Cầu A'$q$,'tỷ lệ bảo hành > 100%');
select t.fails($q$update cong_trinh set thoi_han_bao_hanh_thang=300 where ten='Cầu A'$q$,'thời hạn bảo hành quá 240 tháng');
select t.fails($q$update cong_trinh set bao_hanh_da_hoan_tra=-1 where ten='Cầu A'$q$,'tiền bảo hành hoàn trả âm');
select t.fails($q$update cong_trinh set gia_tri_quyet_toan=-5 where ten='Cầu A'$q$,'giá trị quyết toán âm');
select t.fails($q$update cong_trinh set tam_ung_thuc_nhan=-5 where ten='Cầu A'$q$,'tạm ứng thực nhận âm');
select t.fails($q$update cong_trinh set bao_hanh_trang_thai='xyz' where ten='Cầu A'$q$,'trạng thái giải ngân bảo hành không hợp lệ');
select t.fails($q$update cong_trinh set ma_so_thue_cdt='12345' where ten='Cầu A'$q$,'mã số thuế sai định dạng (5 số)');
select t.fails($q$update cong_trinh set ma_so_thue_cdt='0101234567-1' where ten='Cầu A'$q$,'mã số thuế chi nhánh sai định dạng');
select t.eq(t.cnt($q$update cong_trinh set ma_so_thue_cdt='0101234567' where ten='Cầu A'$q$),1::bigint,'mã số thuế 10 số hợp lệ');
select t.fails($q$update cong_trinh set trang_thai='xyz' where ten='Cầu A'$q$,'trạng thái công trình không hợp lệ');
select t.eq(t.cnt($q$update cong_trinh set trang_thai='chuan_bi' where ten='Đường B'$q$),1::bigint,'trạng thái mới: Chuẩn bị');
select t.eq(t.cnt($q$update cong_trinh set trang_thai='dang_bao_hanh' where ten='Đường B'$q$),1::bigint,'trạng thái mới: Đang bảo hành');
select t.eq(t.cnt($q$update cong_trinh set trang_thai='ket_thuc_bao_hanh' where ten='Đường B'$q$),1::bigint,'trạng thái mới: Đã kết thúc bảo hành');
update cong_trinh set trang_thai='dang_thuc_hien' where ten='Đường B';
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select t.eq(t.cnt($q$update cong_trinh set tam_ung_ty_le=50, bao_hanh_ty_le=50, gia_tri_quyet_toan=1 where ten='Cầu A'$q$),0::bigint,'kế toán không sửa được tạm ứng/bảo hành/quyết toán');
-- sao lưu, phục hồi
select t.as_user('00000000-0000-0000-0000-0000000000a1');
create temp table bk4 as select xuat_sao_luu() as j; grant all on bk4 to authenticated;
update cong_trinh set tam_ung_ty_le=0, tam_ung_thuc_nhan=0, bao_hanh_ty_le=0, gia_tri_quyet_toan=null, ma_so_thue_cdt='', thoi_han_bao_hanh_thang=null where ten='Cầu A';
select phuc_hoi_sao_luu((select j from bk4));
select t.eq((select tam_ung_ty_le::int||'|'||tam_ung_thuc_nhan::bigint||'|'||bao_hanh_ty_le::int||'|'||gia_tri_quyet_toan::bigint||'|'||ma_so_thue_cdt||'|'||thoi_han_bao_hanh_thang from cong_trinh where ten='Cầu A'),'15|300000000|5|1900000000|0101234567|12','phục hồi đủ các trường hợp đồng, tạm ứng, bảo hành');
select phuc_hoi_sao_luu((select jsonb_set(j,'{cong_trinh}',(select jsonb_agg(e - 'tam_ung_ty_le' - 'tam_ung_thuc_nhan' - 'bao_hanh_ty_le' - 'bao_hanh_trang_thai' - 'bao_hanh_da_hoan_tra' - 'ma_so_thue_cdt') from jsonb_array_elements(j->'cong_trinh') e)) from bk4));
select t.eq((select count(*) from cong_trinh),2::bigint,'phục hồi tệp sao lưu cũ (chưa có các trường mới) không lỗi');

\echo ===== TẤT CẢ KIỂM THỬ ĐẠT =====
