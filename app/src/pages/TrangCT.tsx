import { NavLink, useParams } from 'react-router-dom'
import { useEffect } from 'react'
import { useCT } from '../lib/ct'
import { useAuth } from '../lib/auth'
import { fmtNgay, fmtTien, loaiTT, TRANG_THAI } from '../lib/tinh'
import { BH_TRANG_THAI, hanBaoHanh, tinhHopDong } from '../lib/hopdong'
import { hanHopDong } from '../lib/han'
import { Dang, Huy, Nut, Rong, The, TieuDe } from '../components/ui'
import ChonCongTrinh from '../components/ChonCongTrinh'
import { useNavigate } from 'react-router-dom'
import { useState } from 'react'
import { FormCT } from './DanhSachCT'
import NhapVT from './ct/NhapVT'
import ChiPhi from './ct/ChiPhi'
import VatTuMau from './ct/VatTuMau'
import THVT from './ct/THVT'
import THCP from './ct/THCP'
import TaiChinh from './ct/TaiChinh'
import KLHopDong from './ct/KLHopDong'
import KLHoanThanh from './ct/KLHoanThanh'
import ThanhToan from './ct/ThanhToan'
import TienDoThucHien from '../components/TienDo'
import { tongHopHangMuc, useHangMuc } from './ct/hangmuc'
import { so } from '../lib/tinh'

const TABS = [['thong-tin', 'Thông tin'], ['kl-hop-dong', 'Khối lượng hợp đồng'], ['hoan-thanh', 'Khối lượng hoàn thành'], ['vat-tu-mau', 'Vật tư theo dự toán'], ['nhap-vt', 'Nhập vật tư'], ['chi-phi', 'Chi phí'], ['th-vt', 'TH vật tư'], ['th-cp', 'TH chi phí'], ['tai-chinh', 'Tài chính']] as const

export default function TrangCT() {
  const { id, tab } = useParams()
  const { ds, dangTai, chon } = useCT()
  const { isAdmin } = useAuth()
  const nav = useNavigate()
  const [doi, setDoi] = useState(false)
  const ct = ds.find((c) => c.id === id)
  useEffect(() => { if (id && ct) chon(id) }, [id, ct?.id]) // eslint-disable-line react-hooks/exhaustive-deps
  if (dangTai) return <Dang />
  if (!ct) return <Rong t="Không tìm thấy công trình hoặc bạn chưa được cấp quyền." />
  return (
    <div className="space-y-3">
      <div className="the the-vang flex items-center gap-3 !py-2">
        <div className="min-w-0 flex-1"><div className="text-xs font-semibold uppercase tracking-wide text-slate-500">Công trình</div><div className="line-clamp-3 font-extrabold leading-snug text-brand">{ct.ten}</div></div>
        <Nut mau="phu" className="min-h-10 shrink-0 px-3 text-sm" onClick={() => setDoi(true)}>🔄 Đổi công trình</Nut>
      </div>
      <div className="-mx-3 overflow-x-auto px-3"><div className="flex w-max gap-2">
        {TABS.map(([k, t]) => <NavLink key={k} to={`/ct/${ct.id}/${k}`} className={({ isActive }) => `tab-ct ${isActive ? 'active' : ''}`}>{t}</NavLink>)}
      </div></div>
      {ct.luu_tru && <div className="rounded-xl bg-slate-200 p-2 text-center text-sm">📦 Công trình đã lưu trữ (chỉ để tra cứu)</div>}
      {doi && <ChonCongTrinh tieuDe="Chuyển sang công trình khác" dong={() => setDoi(false)} chon={(nid) => { chon(nid); setDoi(false); nav(`/ct/${nid}/${tab ?? 'thong-tin'}`) }} />}
      {tab === 'thong-tin' && <ThongTin ct={ct} sua={isAdmin} />}
      {tab === 'kl-hop-dong' && <KLHopDong cong={ct} />}
      {tab === 'hoan-thanh' && <KLHoanThanh cong={ct} />}
      {tab === 'vat-tu-mau' && <VatTuMau ct={ct.id} />}
      {tab === 'nhap-vt' && <NhapVT ct={ct.id} />}
      {tab === 'chi-phi' && <ChiPhi ct={ct.id} />}
      {tab === 'th-vt' && <THVT ct={ct.id} />}
      {tab === 'th-cp' && <THCP ct={ct.id} />}
      {tab === 'tai-chinh' && <TaiChinh ct={ct.id} />}
    </div>
  )
}

function ThongTin({ ct, sua }: { ct: NonNullable<ReturnType<typeof useCT>['hienTai']>; sua: boolean }) {
  const { tai } = useCT(); const [mo, setMo] = useState(false)
  const conHan = hanHopDong(ct); const t = tinhHopDong(ct); const bh = hanBaoHanh(ct)
  const dong = (a: string, b: string, tuTinh = false) => <div className="flex justify-between gap-3 border-b py-2"><span className="text-slate-500">{a}{tuTinh && <i className="text-xs"> (tự tính)</i>}</span><b className="num text-right">{b || '—'}</b></div>
  const tien = (v: unknown) => fmtTien(v) + ' đ'
  return (
    <div>
      <TieuDe phai={sua && <Nut onClick={() => setMo(true)}>✏️ Sửa</Nut>}>{ct.ten}</TieuDe>
      <The>
        <div className="mb-2 flex flex-wrap items-center gap-2"><Huy loai={loaiTT(ct.trang_thai)}>{TRANG_THAI[ct.trang_thai] ?? ct.trang_thai}</Huy><h3 className="font-bold text-brand">Thông tin hợp đồng</h3></div>
        {dong('Chủ đầu tư', ct.chu_dau_tu)}{dong('Mã số thuế chủ đầu tư', ct.ma_so_thue_cdt ?? '')}{dong('Địa điểm', ct.dia_diem)}
        {dong('Số hợp đồng', ct.so_hop_dong ?? '')}{dong('Ngày ký hợp đồng', fmtNgay(ct.ngay_ky_hop_dong))}
        {dong('Giá trị hợp đồng', tien(ct.gia_tri_hop_dong))}{dong('Thời gian thực hiện hợp đồng', ct.tien_do ?? '')}
        {dong('Ngày bắt đầu thực hiện (khởi công)', fmtNgay(ct.ngay_khoi_cong))}{dong('Ngày hoàn thành theo hợp đồng', fmtNgay(ct.ngay_hoan_thanh_dk))}
        {conHan && <div className="flex justify-between gap-3 border-b py-2"><span className="text-slate-500">Thời hạn hợp đồng</span><Huy loai={conHan.loai}>{conHan.chu}</Huy></div>}
        {dong('Ngày hoàn thành thực tế', fmtNgay(ct.ngay_hoan_thanh_thuc_te))}
        {dong('Năm thực hiện', String(ct.nam))}{dong('Ghi chú', ct.ghi_chu)}
      </The>
      <The className="mt-3">
        <h3 className="mb-1 font-bold text-brand">Tạm ứng hợp đồng</h3>
        {dong('Tỷ lệ tạm ứng', `${so(ct.tam_ung_ty_le)}%`)}{dong('Số tiền tạm ứng theo hợp đồng', tien(t.tamUngTheoHD), true)}
        {dong('Số tiền tạm ứng thực tế đã nhận', tien(ct.tam_ung_thuc_nhan))}{dong('Ngày nhận tạm ứng', fmtNgay(ct.ngay_nhan_tam_ung))}
      </The>
      <The className="mt-3">
        <h3 className="mb-1 font-bold text-brand">Bàn giao và bảo hành</h3>
        {dong('Ngày ký biên bản nghiệm thu bàn giao', fmtNgay(ct.ngay_ky_bb_ban_giao))}
        {dong('Giá trị quyết toán công trình', t.coQuyetToan ? tien(ct.gia_tri_quyet_toan) : 'Chưa quyết toán')}
        {dong('Tỷ lệ bảo hành', `${so(ct.bao_hanh_ty_le)}% giá trị hợp đồng`)}{dong('Số tiền bảo hành', tien(t.bhTien), true)}
        {dong('Ngày bắt đầu bảo hành', fmtNgay(t.batDauBH))}{dong('Thời hạn bảo hành', ct.thoi_han_bao_hanh_thang != null ? `${ct.thoi_han_bao_hanh_thang} tháng` : '')}
        {dong('Ngày hoàn thành bảo hành', fmtNgay(t.ketThucBH), true)}
        {bh && <div className="flex justify-between gap-3 border-b py-2"><span className="text-slate-500">Thời hạn bảo hành</span><Huy loai={bh.loai}>{bh.chu}</Huy></div>}
        {dong('Trạng thái giải ngân tiền bảo hành', BH_TRANG_THAI[ct.bao_hanh_trang_thai ?? 'chua_den_han'] ?? '')}
        {dong('Số tiền bảo hành đã được hoàn trả', tien(ct.bao_hanh_da_hoan_tra))}{dong('Số tiền đang bị giữ lại bảo hành', tien(t.bhGiuLai), true)}
      </The>
      <TienDoKhoi ct={ct} />
      <ThanhToan cong={ct} />
      {mo && <FormCT ct={ct} dong={() => setMo(false)} xong={() => { setMo(false); tai() }} />}
    </div>
  )
}

function TienDoKhoi({ ct }: { ct: NonNullable<ReturnType<typeof useCT>['hienTai']> }) {
  const q = useHangMuc(ct.id)
  if (q.loi && !q.cu) return null
  const all = q.data ?? []
  const tk = tongHopHangMuc(all, so(ct.gia_tri_hop_dong))
  return (
    <div className="mt-3">
      <TienDoThucHien gtThucHien={tk.gtThucHien} mau={tk.mau} tyLe={tk.tyLe} phu={all.length ? `${tk.soHoanThanh}/${all.length} hạng mục đã hoàn thành 100%` : 'Chưa có khối lượng hợp đồng. Admin nhập ở thẻ “Khối lượng hợp đồng”.'} />
    </div>
  )
}
