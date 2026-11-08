import { homNay, so, soNgayConLai } from './tinh'

/** Cộng n tháng vào ngày yyyy-mm-dd, giữ cuối tháng (31/01 + 1 tháng = 28/02) — giống cách cơ sở dữ liệu tính */
export function congThang(iso: string, n: number): string {
  const [y, m, d] = iso.slice(0, 10).split('-').map(Number)
  const t = m - 1 + n, yy = y + Math.floor(t / 12), mm = ((t % 12) + 12) % 12
  const cuoi = new Date(Date.UTC(yy, mm + 1, 0)).getUTCDate()
  return `${yy}-${String(mm + 1).padStart(2, '0')}-${String(Math.min(d, cuoi)).padStart(2, '0')}`
}
/** Mã số thuế: 10 số, hoặc 10 số + "-" + 3 số (đơn vị phụ thuộc). Để trống cũng hợp lệ. */
export const laMST = (s: string) => s.trim() === '' || /^\d{10}(-\d{3})?$/.test(s.trim())

export const BH_TRANG_THAI: Record<string, string> = {
  chua_den_han: 'Chưa đến hạn', den_han: 'Đến hạn, chưa giải ngân', giai_ngan_mot_phan: 'Đã giải ngân một phần', da_giai_ngan: 'Đã giải ngân hết',
}
export const NGUONG_BAO_HANH_NGAY = 30

type HD = {
  gia_tri_hop_dong?: number | string | null; tam_ung_ty_le?: number | string | null; bao_hanh_ty_le?: number | string | null
  bao_hanh_da_hoan_tra?: number | string | null; ngay_bat_dau_bao_hanh?: string | null; ngay_ky_bb_ban_giao?: string | null
  thoi_han_bao_hanh_thang?: number | string | null; gia_tri_quyet_toan?: number | string | null
  trang_thai?: string; luu_tru?: boolean; bao_hanh_trang_thai?: string | null
}
const co = (v: unknown) => v !== null && v !== undefined && v !== ''

/** Các số TÍNH TỪ tỷ lệ/ngày — không lưu, nên sửa giá trị hợp đồng là tự đúng */
export function tinhHopDong(c: HD) {
  const hd = so(c.gia_tri_hop_dong)
  const tamUngTheoHD = Math.round((hd * so(c.tam_ung_ty_le)) / 100)
  const bhTien = Math.round((hd * so(c.bao_hanh_ty_le)) / 100)
  const bhGiuLai = Math.max(bhTien - so(c.bao_hanh_da_hoan_tra), 0)
  const batDauBH = c.ngay_bat_dau_bao_hanh || c.ngay_ky_bb_ban_giao || null
  const ketThucBH = batDauBH && co(c.thoi_han_bao_hanh_thang) ? congThang(batDauBH, Number(c.thoi_han_bao_hanh_thang)) : null
  const coQuyetToan = co(c.gia_tri_quyet_toan)
  return { hd, tamUngTheoHD, bhTien, bhGiuLai, batDauBH, ketThucBH, coQuyetToan, coSo: coQuyetToan ? so(c.gia_tri_quyet_toan) : hd }
}

/** Cảnh báo bảo hành sắp hết hạn (≤ 30 ngày) hoặc đã hết hạn mà chưa kết thúc */
export function hanBaoHanh(c: HD, hom: string = homNay()) {
  if (c.luu_tru || c.trang_thai === 'ket_thuc_bao_hanh') return null
  const t = tinhHopDong(c)
  if (!t.ketThucBH) return null
  const n = soNgayConLai(t.ketThucBH, hom)
  if (n > NGUONG_BAO_HANH_NGAY) return null
  const conGiu = c.bao_hanh_trang_thai !== 'da_giai_ngan' ? t.bhGiuLai : 0
  return { ngay: n, ketThuc: t.ketThucBH, giuLai: conGiu, loai: (n <= 0 ? 'vuot' : 'dat') as 'vuot' | 'dat',
    chu: n < 0 ? `ĐÃ HẾT BẢO HÀNH ${-n} NGÀY` : n === 0 ? 'HẾT BẢO HÀNH HÔM NAY' : `CÒN ${n} NGÀY` }
}
