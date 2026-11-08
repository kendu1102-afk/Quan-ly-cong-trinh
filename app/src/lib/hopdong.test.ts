import { describe, expect, it } from 'vitest'
import { congThang, hanBaoHanh, laMST, tinhHopDong } from './hopdong'

describe('cộng tháng (ngày hết bảo hành)', () => {
  it('cuối tháng, năm nhuận, qua năm', () => {
    expect(congThang('2026-01-31', 1)).toBe('2026-02-28'); expect(congThang('2028-02-29', 12)).toBe('2029-02-28')
    expect(congThang('2026-12-15', 2)).toBe('2027-02-15'); expect(congThang('2026-06-30', 24)).toBe('2028-06-30'); expect(congThang('2026-05-10', 0)).toBe('2026-05-10')
    expect(congThang('2027-12-31', 2)).toBe('2028-02-29')
  })
})
describe('mã số thuế', () => {
  it('hợp lệ / không hợp lệ', () => {
    expect(laMST('0101234567')).toBe(true); expect(laMST('0101234567-001')).toBe(true); expect(laMST('')).toBe(true)
    expect(laMST('12345')).toBe(false); expect(laMST('0101234567-1')).toBe(false); expect(laMST('01012345678')).toBe(false); expect(laMST('abc4567890')).toBe(false)
  })
})
describe('tính tạm ứng, bảo hành, cơ sở phải thu', () => {
  const c = { gia_tri_hop_dong: 2000000000, tam_ung_ty_le: 15, bao_hanh_ty_le: 5, bao_hanh_da_hoan_tra: 30000000, ngay_ky_bb_ban_giao: '2026-01-31', thoi_han_bao_hanh_thang: 12 }
  it('số tự tính', () => {
    const t = tinhHopDong(c)
    expect(t.tamUngTheoHD).toBe(300000000); expect(t.bhTien).toBe(100000000); expect(t.bhGiuLai).toBe(70000000)
    expect(t.batDauBH).toBe('2026-01-31'); expect(t.ketThucBH).toBe('2027-01-31'); expect(t.coSo).toBe(2000000000); expect(t.coQuyetToan).toBe(false)
  })
  it('sửa giá trị hợp đồng thì số tự tính đổi theo', () => { expect(tinhHopDong({ ...c, gia_tri_hop_dong: 2200000000 }).bhTien).toBe(110000000) })
  it('có giá trị quyết toán thì làm cơ sở phải thu', () => { expect(tinhHopDong({ ...c, gia_tri_quyet_toan: 1900000000 }).coSo).toBe(1900000000) })
  it('quyết toán bằng 0 vẫn được coi là đã nhập', () => { expect(tinhHopDong({ ...c, gia_tri_quyet_toan: 0 }).coQuyetToan).toBe(true) })
  it('hoàn trả vượt thì số giữ lại không âm', () => { expect(tinhHopDong({ ...c, bao_hanh_da_hoan_tra: 999999999 }).bhGiuLai).toBe(0) })
  it('ngày bắt đầu bảo hành riêng được ưu tiên', () => { expect(tinhHopDong({ ...c, ngay_bat_dau_bao_hanh: '2026-03-01' }).ketThucBH).toBe('2027-03-01') })
  it('thiếu thời hạn thì chưa có ngày hết bảo hành', () => { expect(tinhHopDong({ ...c, thoi_han_bao_hanh_thang: null }).ketThucBH).toBe(null) })
})
describe('cảnh báo bảo hành', () => {
  const c = { gia_tri_hop_dong: 1000000000, bao_hanh_ty_le: 5, ngay_ky_bb_ban_giao: '2025-11-20', thoi_han_bao_hanh_thang: 12, trang_thai: 'dang_bao_hanh' }
  it('còn 12 ngày → cảnh báo kèm tiền đang giữ', () => { const h = hanBaoHanh(c, '2026-11-08')!; expect(h.chu).toBe('CÒN 12 NGÀY'); expect(h.giuLai).toBe(50000000) })
  it('còn 31 ngày → chưa cảnh báo', () => { expect(hanBaoHanh({ ...c, ngay_ky_bb_ban_giao: '2025-12-09' }, '2026-11-08')).toBe(null) })
  it('đã hết hạn → báo đỏ', () => { const h = hanBaoHanh(c, '2026-11-25')!; expect(h.chu).toBe('ĐÃ HẾT BẢO HÀNH 5 NGÀY'); expect(h.loai).toBe('vuot') })
  it('đã kết thúc bảo hành / đã giải ngân', () => {
    expect(hanBaoHanh({ ...c, trang_thai: 'ket_thuc_bao_hanh' }, '2026-11-08')).toBe(null)
    expect(hanBaoHanh({ ...c, bao_hanh_trang_thai: 'da_giai_ngan' }, '2026-11-08')!.giuLai).toBe(0)
  })
})
