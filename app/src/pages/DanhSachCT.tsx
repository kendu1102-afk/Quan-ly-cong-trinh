import { useMemo, useState, type ReactNode } from 'react'
import { useNavigate } from 'react-router-dom'
import { supabase } from '../lib/supabase'
import { useAuth } from '../lib/auth'
import { useDuLieu } from '../lib/dulieu'
import { useCT, type CongTrinh } from '../lib/ct'
import { DA_XONG_THI_CONG, docSo, fmtNgay, fmtTien, loaiTT, so, TRANG_THAI } from '../lib/tinh'
import { BH_TRANG_THAI, hanBaoHanh, laMST, tinhHopDong } from '../lib/hopdong'
import { hanHopDong } from '../lib/han'
import { Huy, Loi, Modal, Nut, Rong, The, TieuDe, Truong, o } from '../components/ui'
import { thongBao } from '../lib/thongbao'
import { NGUONG_CANH_BAO_CHI_PHI } from './TongQuan'

const trong: Record<string, string> = {
  ten: '', chu_dau_tu: '', ma_so_thue_cdt: '', dia_diem: '', nam: String(new Date().getFullYear()), trang_thai: 'dang_thuc_hien', ghi_chu: '',
  so_hop_dong: '', ngay_ky_hop_dong: '', gia_tri_hop_dong: '', tien_do: '', ngay_khoi_cong: '', ngay_hoan_thanh_dk: '', ngay_hoan_thanh_thuc_te: '',
  tam_ung_ty_le: '', tam_ung_thuc_nhan: '', ngay_nhan_tam_ung: '',
  ngay_ky_bb_ban_giao: '', gia_tri_quyet_toan: '', bao_hanh_ty_le: '', ngay_bat_dau_bao_hanh: '', thoi_han_bao_hanh_thang: '',
  bao_hanh_trang_thai: 'chua_den_han', bao_hanh_da_hoan_tra: '',
}
// Nhóm cột theo tệp SQL: nếu Supabase chưa chạy tệp đó, vẫn lưu được phần còn lại và báo rõ
const COT_05 = ['so_hop_dong', 'ngay_ky_hop_dong', 'tien_do', 'ngay_ky_bb_ban_giao']
const COT_07 = ['ma_so_thue_cdt', 'ngay_hoan_thanh_thuc_te', 'tam_ung_ty_le', 'tam_ung_thuc_nhan', 'ngay_nhan_tam_ung', 'gia_tri_quyet_toan',
  'bao_hanh_ty_le', 'ngay_bat_dau_bao_hanh', 'thoi_han_bao_hanh_thang', 'bao_hanh_trang_thai', 'bao_hanh_da_hoan_tra']

const Nhom = ({ t, children }: { t: string; children: ReactNode }) => (
  <div className="khoi space-y-3 rounded-2xl p-3"><h4 className="font-bold text-brand">{t}</h4>{children}</div>
)
const TuTinh = ({ t, v }: { t: string; v: ReactNode }) => (
  <div className="flex items-center justify-between gap-2 rounded-xl bg-white/70 px-3 py-2 text-sm"><span className="text-slate-600">{t} <i className="text-xs">(tự tính)</i></span><b className="num text-brand">{v}</b></div>
)

export function FormCT({ ct, xong, dong }: { ct?: CongTrinh; xong: () => void; dong: () => void }) {
  const [f, setF] = useState<Record<string, string>>(ct ? { ...trong, ...Object.fromEntries(Object.entries(ct).map(([k, v]) => [k, v == null ? '' : String(v)])) } : trong)
  const [loi, setLoi] = useState(''); const [ban, setBan] = useState(false)
  const set = (k: string) => (e: { target: { value: string } }) => setF((x) => ({ ...x, [k]: e.target.value }))
  const tien = (k: string) => (f[k] === '' ? 0 : docSo(f[k]))
  const hd = tien('gia_tri_hop_dong')
  const xem = tinhHopDong({ gia_tri_hop_dong: hd, tam_ung_ty_le: tien('tam_ung_ty_le'), bao_hanh_ty_le: tien('bao_hanh_ty_le'), bao_hanh_da_hoan_tra: tien('bao_hanh_da_hoan_tra'),
    ngay_bat_dau_bao_hanh: f.ngay_bat_dau_bao_hanh, ngay_ky_bb_ban_giao: f.ngay_ky_bb_ban_giao, thoi_han_bao_hanh_thang: f.thoi_han_bao_hanh_thang })

  const luu = async (e: React.FormEvent) => {
    e.preventDefault(); setLoi('')
    if (!f.ten.trim()) return setLoi('Nhập tên công trình')
    const so_ = { gia_tri_hop_dong: hd, tam_ung_ty_le: tien('tam_ung_ty_le'), tam_ung_thuc_nhan: tien('tam_ung_thuc_nhan'), bao_hanh_ty_le: tien('bao_hanh_ty_le'), bao_hanh_da_hoan_tra: tien('bao_hanh_da_hoan_tra') }
    if (Object.values(so_).some((v) => !Number.isFinite(v) || v < 0)) return setLoi('Các ô số tiền và tỷ lệ phải là số từ 0 trở lên')
    if (so_.tam_ung_ty_le > 100 || so_.bao_hanh_ty_le > 100) return setLoi('Tỷ lệ tạm ứng và tỷ lệ bảo hành không được quá 100%')
    if (!laMST(f.ma_so_thue_cdt)) return setLoi('Mã số thuế chủ đầu tư phải gồm 10 số (hoặc 10 số - 3 số với đơn vị phụ thuộc), ví dụ 0101234567 hoặc 0101234567-001')
    if (hd > 0 && so_.tam_ung_thuc_nhan > hd) return setLoi('Số tiền tạm ứng thực nhận không được lớn hơn giá trị hợp đồng')
    if (xem.bhTien > 0 && so_.bao_hanh_da_hoan_tra > xem.bhTien) return setLoi(`Số tiền bảo hành đã hoàn trả không được lớn hơn số tiền bảo hành (${fmtTien(xem.bhTien)} đ)`)
    const qt = f.gia_tri_quyet_toan === '' ? null : docSo(f.gia_tri_quyet_toan)
    if (qt !== null && !(qt >= 0)) return setLoi('Giá trị quyết toán không hợp lệ')
    const th = f.thoi_han_bao_hanh_thang === '' ? null : Number(f.thoi_han_bao_hanh_thang)
    if (th !== null && !(Number.isInteger(th) && th >= 0 && th <= 240)) return setLoi('Thời hạn bảo hành là số tháng (0 – 240)')
    if (f.ngay_khoi_cong && f.ngay_hoan_thanh_dk && f.ngay_hoan_thanh_dk < f.ngay_khoi_cong) return setLoi('Ngày hoàn thành theo hợp đồng không được trước ngày khởi công')
    if (f.ngay_khoi_cong && f.ngay_hoan_thanh_thuc_te && f.ngay_hoan_thanh_thuc_te < f.ngay_khoi_cong) return setLoi('Ngày hoàn thành thực tế không được trước ngày khởi công')
    const row: Record<string, unknown> = {
      ten: f.ten.trim(), chu_dau_tu: f.chu_dau_tu, dia_diem: f.dia_diem, gia_tri_hop_dong: hd, ngay_khoi_cong: f.ngay_khoi_cong || null,
      ngay_hoan_thanh_dk: f.ngay_hoan_thanh_dk || null, nam: Number(f.nam) || new Date().getFullYear(), ghi_chu: f.ghi_chu, trang_thai: f.trang_thai,
      so_hop_dong: f.so_hop_dong.trim(), ngay_ky_hop_dong: f.ngay_ky_hop_dong || null, tien_do: f.tien_do.trim(), ngay_ky_bb_ban_giao: f.ngay_ky_bb_ban_giao || null,
      ma_so_thue_cdt: f.ma_so_thue_cdt.trim(), ngay_hoan_thanh_thuc_te: f.ngay_hoan_thanh_thuc_te || null, tam_ung_ty_le: so_.tam_ung_ty_le,
      tam_ung_thuc_nhan: so_.tam_ung_thuc_nhan, ngay_nhan_tam_ung: f.ngay_nhan_tam_ung || null, gia_tri_quyet_toan: qt, bao_hanh_ty_le: so_.bao_hanh_ty_le,
      ngay_bat_dau_bao_hanh: f.ngay_bat_dau_bao_hanh || null, thoi_han_bao_hanh_thang: th, bao_hanh_trang_thai: f.bao_hanh_trang_thai, bao_hanh_da_hoan_tra: so_.bao_hanh_da_hoan_tra,
    }
    const gui = (r: Record<string, unknown>) => ct ? supabase.from('cong_trinh').update(r, { count: 'exact' }).eq('id', ct.id).eq('version', ct.version) : supabase.from('cong_trinh').insert(r)
    setBan(true)
    let r = await gui(row); const thieu: string[] = []
    // Supabase chưa chạy tệp 07 / 05: bỏ các cột chưa có, lưu phần còn lại và báo rõ cần chạy tệp nào
    for (const [nhom, tep] of [[COT_07, '07'], [COT_05, '05']] as const) {
      if (r.error && nhom.some((c) => r.error!.message.includes(c))) { nhom.forEach((c) => delete row[c]); thieu.push(tep); r = await gui(row) }
    }
    if (r.error && row.trang_thai !== 'dang_thuc_hien' && /trang_thai_check/.test(r.error.message)) { thieu.push('07'); row.trang_thai = 'dang_thuc_hien'; r = await gui(row) }
    setBan(false)
    if (r.error) return setLoi(r.error.message)
    if (ct && r.count === 0) return setLoi('Dữ liệu đã được người khác sửa trước. Hãy đóng và mở lại để lấy bản mới nhất.')
    if (thieu.length) thongBao(`Đã lưu phần thông tin cơ bản. Một số ô mới CHƯA lưu được vì Supabase chưa chạy tệp SQL ${[...new Set(thieu)].sort().join(', ')}.`, 'canhbao')
    else thongBao('Đã lưu công trình')
    xong()
  }
  return (
    <Modal tieuDe={ct ? 'Sửa công trình' : 'Thêm công trình'} dong={dong}>
      <form onSubmit={luu} className="space-y-3">
        <Nhom t="1. Thông tin chung">
          <Truong nhan="Tên công trình *"><input className={o} value={f.ten} onChange={set('ten')} /></Truong>
          <Truong nhan="Địa điểm xây dựng"><input className={o} value={f.dia_diem} onChange={set('dia_diem')} /></Truong>
          <Truong nhan="Chủ đầu tư"><input className={o} value={f.chu_dau_tu} onChange={set('chu_dau_tu')} /></Truong>
          <Truong nhan="Mã số thuế chủ đầu tư"><input className={o} inputMode="numeric" value={f.ma_so_thue_cdt} onChange={set('ma_so_thue_cdt')} placeholder="10 số, vd 0101234567" /></Truong>
          <div className="grid grid-cols-2 gap-3">
            <Truong nhan="Năm thực hiện"><input className={o} inputMode="numeric" value={f.nam} onChange={set('nam')} /></Truong>
            <Truong nhan="Tình trạng"><select className={o} value={f.trang_thai} onChange={set('trang_thai')}>{Object.entries(TRANG_THAI).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></Truong>
          </div>
        </Nhom>
        <Nhom t="2. Hợp đồng">
          <div className="grid grid-cols-2 gap-3">
            <Truong nhan="Số hợp đồng"><input className={o} value={f.so_hop_dong} onChange={set('so_hop_dong')} placeholder="vd: 12/2026/HĐ-XD" /></Truong>
            <Truong nhan="Ngày ký hợp đồng"><input type="date" className={o} value={f.ngay_ky_hop_dong} onChange={set('ngay_ky_hop_dong')} /></Truong>
          </div>
          <Truong nhan="Giá trị hợp đồng (đồng)"><input className={o} inputMode="decimal" value={f.gia_tri_hop_dong} onChange={set('gia_tri_hop_dong')} /></Truong>
          <Truong nhan="Thời gian thực hiện hợp đồng"><input className={o} value={f.tien_do} onChange={set('tien_do')} placeholder="vd: 365 ngày, hoặc 12 tháng" /></Truong>
          <div className="grid grid-cols-2 gap-3">
            <Truong nhan="Ngày bắt đầu thực hiện (khởi công)"><input type="date" className={o} value={f.ngay_khoi_cong} onChange={set('ngay_khoi_cong')} /></Truong>
            <Truong nhan="Ngày hoàn thành theo hợp đồng"><input type="date" className={o} value={f.ngay_hoan_thanh_dk} onChange={set('ngay_hoan_thanh_dk')} /></Truong>
          </div>
          <Truong nhan="Ngày hoàn thành thực tế"><input type="date" className={o} value={f.ngay_hoan_thanh_thuc_te} onChange={set('ngay_hoan_thanh_thuc_te')} /></Truong>
        </Nhom>
        <Nhom t="3. Tạm ứng hợp đồng">
          <Truong nhan="Tỷ lệ tạm ứng (%)"><input className={o} inputMode="decimal" value={f.tam_ung_ty_le} onChange={set('tam_ung_ty_le')} placeholder="vd 15" /></Truong>
          <TuTinh t="Số tiền tạm ứng theo hợp đồng" v={`${fmtTien(xem.tamUngTheoHD)} đ`} />
          <div className="grid grid-cols-2 gap-3">
            <Truong nhan="Số tiền tạm ứng thực tế đã nhận"><input className={o} inputMode="decimal" value={f.tam_ung_thuc_nhan} onChange={set('tam_ung_thuc_nhan')} /></Truong>
            <Truong nhan="Ngày nhận tạm ứng"><input type="date" className={o} value={f.ngay_nhan_tam_ung} onChange={set('ngay_nhan_tam_ung')} /></Truong>
          </div>
        </Nhom>
        <Nhom t="4. Bàn giao và bảo hành">
          <Truong nhan="Ngày ký biên bản nghiệm thu bàn giao"><input type="date" className={o} value={f.ngay_ky_bb_ban_giao} onChange={set('ngay_ky_bb_ban_giao')} /></Truong>
          <Truong nhan="Giá trị quyết toán công trình (đồng)"><input className={o} inputMode="decimal" value={f.gia_tri_quyet_toan} onChange={set('gia_tri_quyet_toan')} placeholder="để trống nếu chưa quyết toán" /></Truong>
          <Truong nhan="Tỷ lệ bảo hành (% giá trị hợp đồng)"><input className={o} inputMode="decimal" value={f.bao_hanh_ty_le} onChange={set('bao_hanh_ty_le')} placeholder="vd 5" /></Truong>
          <TuTinh t="Số tiền bảo hành" v={`${fmtTien(xem.bhTien)} đ`} />
          <div className="grid grid-cols-2 gap-3">
            <Truong nhan="Ngày bắt đầu bảo hành"><input type="date" className={o} value={f.ngay_bat_dau_bao_hanh} onChange={set('ngay_bat_dau_bao_hanh')} /></Truong>
            <Truong nhan="Thời hạn bảo hành (tháng)"><input className={o} inputMode="numeric" value={f.thoi_han_bao_hanh_thang} onChange={set('thoi_han_bao_hanh_thang')} placeholder="vd 12" /></Truong>
          </div>
          {!f.ngay_bat_dau_bao_hanh && f.ngay_ky_bb_ban_giao && <div className="text-xs text-slate-600">Để trống ngày bắt đầu bảo hành thì lấy ngày ký biên bản nghiệm thu bàn giao.</div>}
          <TuTinh t="Ngày hoàn thành bảo hành" v={xem.ketThucBH ? fmtNgay(xem.ketThucBH) : '—'} />
          <Truong nhan="Trạng thái giải ngân tiền bảo hành"><select className={o} value={f.bao_hanh_trang_thai} onChange={set('bao_hanh_trang_thai')}>{Object.entries(BH_TRANG_THAI).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></Truong>
          <Truong nhan="Số tiền bảo hành đã được hoàn trả"><input className={o} inputMode="decimal" value={f.bao_hanh_da_hoan_tra} onChange={set('bao_hanh_da_hoan_tra')} /></Truong>
          <TuTinh t="Số tiền đang bị giữ lại bảo hành" v={`${fmtTien(xem.bhGiuLai)} đ`} />
        </Nhom>
        <Truong nhan="Ghi chú"><textarea className={o} rows={2} value={f.ghi_chu} onChange={set('ghi_chu')} /></Truong>
        {f.ngay_hoan_thanh_thuc_te && !DA_XONG_THI_CONG.includes(f.trang_thai) && <div className="rounded-xl bg-amber-50 p-2 text-sm text-warn">Đã có ngày hoàn thành thực tế: nên chuyển “Tình trạng” sang Đã hoàn thành hoặc Đang bảo hành.</div>}
        <Loi t={loi} />
        <Nut type="submit" className="w-full" disabled={ban}>{ban ? 'Đang lưu…' : 'Lưu'}</Nut>
      </form>
    </Modal>
  )
}

type TQ = { cong_trinh_id: string; vt_tong?: number; cp_tong?: number; tong_thanh_toan?: number; tong_da_nhan?: number; gia_tri_thuc_hien?: number; gia_tri_hop_dong?: number }
const Chi = ({ t, v, c = 'text-brand' }: { t: string; v: string; c?: string }) => (
  <div className="rounded-xl bg-white/70 px-2 py-1.5"><div className="text-[11px] text-slate-500">{t}</div><div className={`num text-sm font-bold ${c}`}>{v}</div></div>
)

export default function DanhSachCT() {
  const { isAdmin } = useAuth()
  const { ds, chon, tai } = useCT()
  const nav = useNavigate()
  const [q, setQ] = useState(''); const [luuTru, setLT] = useState(false); const [them, setThem] = useState(false); const [tt, setTt] = useState('')
  const tq = useDuLieu<TQ[]>(() => supabase.from('v_tong_quan_cong_trinh').select('*') as never, [], ['phieu_nhap_vt', 'chi_phi', 'cong_trinh', 'thanh_toan', 'hang_muc_hop_dong'], 'cache-tq-ds')
  const theoId = useMemo(() => new Map((tq.data ?? []).map((x) => [x.cong_trinh_id, x])), [tq.data])
  const bo = (s: string) => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd')
  const loc = ds.filter((c) => c.luu_tru === luuTru && (!tt || c.trang_thai === tt) && bo(`${c.ten} ${c.chu_dau_tu} ${c.dia_diem} ${c.so_hop_dong ?? ''}`).includes(bo(q)))
  return (
    <div className="space-y-3">
      <TieuDe phai={isAdmin && <Nut onClick={() => setThem(true)}>＋ Thêm</Nut>}>Danh sách công trình</TieuDe>
      <input className={o} placeholder="🔍 Tìm theo tên, chủ đầu tư, địa điểm, số hợp đồng…" value={q} onChange={(e) => setQ(e.target.value)} />
      <div className="flex gap-2">
        <Nut mau={!luuTru ? 'chinh' : 'phu'} className="flex-1" onClick={() => setLT(false)}>Đang quản lý</Nut>
        <Nut mau={luuTru ? 'chinh' : 'phu'} className="flex-1" onClick={() => setLT(true)}>📦 Đã lưu trữ</Nut>
      </div>
      <select className={o} value={tt} onChange={(e) => setTt(e.target.value)} aria-label="Lọc theo tình trạng">
        <option value="">Mọi tình trạng</option>{Object.entries(TRANG_THAI).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
      </select>
      {!loc.length && <Rong t={ds.length ? 'Không có công trình phù hợp' : isAdmin ? 'Chưa có công trình. Bấm “＋ Thêm” để tạo.' : 'Bạn chưa được cấp quyền công trình nào. Liên hệ Admin.'} />}
      {loc.map((c) => {
        const s = theoId.get(c.id); const t = tinhHopDong(c)
        const chiPhi = so(s?.vt_tong) + so(s?.cp_tong); const daThu = s ? so(s.tong_da_nhan ?? s.tong_thanh_toan) : 0
        const tienDo = t.hd > 0 && s ? (so(s.gia_tri_thuc_hien) / t.hd) * 100 : null
        const han = hanHopDong(c); const bh = hanBaoHanh(c)
        const vuotCP = t.hd > 0 && !DA_XONG_THI_CONG.includes(c.trang_thai) && s && (so(s.cp_tong) / t.hd) * 100 >= NGUONG_CANH_BAO_CHI_PHI
        return (
          <The key={c.id}>
            <button className="w-full text-left" onClick={() => { chon(c.id); nav(`/ct/${c.id}/thong-tin`) }}>
              <div className="flex items-start justify-between gap-2"><b className="text-lg text-brand">{c.ten}</b><Huy loai={loaiTT(c.trang_thai)}>{TRANG_THAI[c.trang_thai] ?? c.trang_thai}</Huy></div>
              <div className="text-slate-600">{c.chu_dau_tu}{c.dia_diem ? ' · ' + c.dia_diem : ''}</div>
              <div className="mt-1 text-xs text-slate-500 num">{c.so_hop_dong ? `HĐ số ${c.so_hop_dong} · ` : ''}Năm {c.nam}{c.ngay_khoi_cong ? ` · ${fmtNgay(c.ngay_khoi_cong)} → ${fmtNgay(c.ngay_hoan_thanh_dk)}` : ''}</div>
              <div className="mt-2 grid grid-cols-2 gap-1.5 sm:grid-cols-4">
                <Chi t="Giá trị hợp đồng" v={fmtTien(c.gia_tri_hop_dong)} />
                <Chi t="Tổng chi phí (VT + CP)" v={fmtTien(chiPhi)} />
                <Chi t="Đã thu (tạm ứng + TT)" v={fmtTien(daThu)} c="text-ok" />
                <Chi t="Tiến độ thực hiện" v={tienDo === null ? '—' : `${tienDo.toFixed(1)}%`} />
              </div>
              {(han || bh || vuotCP) && (
                <div className="mt-2 flex flex-wrap gap-1.5">
                  {han && han.ngay <= 10 && <Huy loai={han.loai}>⏳ HĐ {han.chu.toLowerCase()}</Huy>}
                  {vuotCP && <Huy loai="dat">💸 Chi phí ≥ {NGUONG_CANH_BAO_CHI_PHI}% hợp đồng</Huy>}
                  {bh && <Huy loai={bh.loai}>🛡 Bảo hành {bh.chu.toLowerCase()}</Huy>}
                </div>
              )}
            </button>
            {isAdmin && (
              <div className="mt-2 flex gap-2">
                <Nut mau="xam" className="flex-1" onClick={async () => {
                  const { error } = await supabase.from('cong_trinh').update({ luu_tru: !c.luu_tru }).eq('id', c.id)
                  error ? thongBao(error.message, 'loi') : (thongBao(c.luu_tru ? 'Đã bỏ lưu trữ' : 'Đã lưu trữ công trình'), tai())
                }}>{c.luu_tru ? 'Bỏ lưu trữ' : '📦 Lưu trữ'}</Nut>
                <Nut mau="do" onClick={async () => {
                  const x = prompt(`XÓA VĨNH VIỄN công trình và TOÀN BỘ vật tư, chi phí của nó.\nBạn nên Sao lưu trước (Quản lý tài khoản > Sao lưu).\nGõ đúng tên công trình để xác nhận:\n${c.ten}`)
                  if (x !== c.ten) return x !== null && thongBao('Tên không khớp, chưa xóa', 'loi')
                  const { error } = await supabase.from('cong_trinh').delete().eq('id', c.id)
                  error ? thongBao(error.message, 'loi') : (thongBao('Đã xóa công trình'), tai())
                }}>Xóa</Nut>
              </div>
            )}
          </The>
        )
      })}
      {them && <FormCT xong={() => { setThem(false); tai() }} dong={() => setThem(false)} />}
    </div>
  )
}
