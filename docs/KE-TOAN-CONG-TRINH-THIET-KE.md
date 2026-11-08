# KẾ TOÁN CÔNG TRÌNH – QUẢN LÝ CHI PHÍ TỰ ĐỘNG
## Phương án công nghệ, thiết kế tổng thể và kết quả Giai đoạn 1

---

## 1. Phương án công nghệ (khuyến nghị)

**Xây tiếp trên hệ thống "Quản lý công trình" đang chạy**, bổ sung phân hệ Kế toán. Không làm một ứng dụng Android riêng.

| Tiêu chí | A. Xây tiếp hệ thống hiện tại (khuyến nghị) | B. Ứng dụng Android riêng, dữ liệu SQLite trên máy |
|---|---|---|
| Dùng trên điện thoại Android | Có: cài từ Chrome như ứng dụng; GĐ5 có thể đóng gói thành tệp APK | Có |
| Nhiều người cùng dùng (Admin + kế toán) | Có sẵn, phân quyền ở cơ sở dữ liệu | Không (mỗi máy một dữ liệu riêng), phải tự xây đồng bộ |
| Đổi / mất điện thoại | Dữ liệu trên mây, đăng nhập máy mới là đủ | Mất nếu không tự sao lưu |
| Mất mạng | Nhập được, tự gửi lại khi có mạng | Tốt hơn (hoàn toàn trên máy) |
| Dữ liệu đã có (công trình, vật tư, chi phí, thanh toán…) | Dùng lại ngay | Phải nhập lại |
| Chi phí duy trì | 0 đồng (Supabase Free + Cloudflare Free) | 0 đồng |
| Công sức và rủi ro | Thấp: nền tảng đã kiểm thử | Cao: làm lại từ đầu |

Hệ thống gồm:
- **Giao diện:** ứng dụng web cài được trên điện thoại (PWA), viết bằng React, tiếng Việt.
- **Dữ liệu, đăng nhập, kho chứng từ:** Supabase (PostgreSQL, gói Free).
- **Địa chỉ truy cập:** Cloudflare (gói Free).
- **Sao lưu:** mỗi đêm trong hệ thống, cộng bản mã hóa cất trên GitHub, cộng tải tệp về máy.

## 2. Đọc chứng từ tự động (OCR / AI) — miễn phí, theo 3 tầng

Hóa đơn ở Việt Nam là hóa đơn điện tử, nên cách chính xác và miễn phí nhất là **đọc trực tiếp tệp hóa đơn điện tử**, không phải chụp ảnh.

| Tầng | Nguồn | Độ chính xác | Ghi chú |
|---|---|---|---|
| 1 | **Tệp XML hóa đơn điện tử** (tải về từ email nhà cung cấp hoặc cổng hóa đơn của Tổng cục Thuế) | Gần như tuyệt đối, đủ **mọi dòng hàng** | Theo định dạng hóa đơn điện tử quy định tại Nghị định 123/2020/NĐ-CP, Thông tư 78/2021/TT-BTC và các văn bản sửa đổi. Đọc ngay trên điện thoại. |
| 2 | **Tệp PDF** có sẵn chữ (hóa đơn PDF, ủy nhiệm chi xuất từ ngân hàng điện tử) | Cao | Lấy chữ trong PDF (pdf.js, miễn phí) rồi tách theo quy tắc. Mỗi mẫu ngân hàng cần quy tắc riêng. |
| 3 | **Ảnh chụp** (camera, JPG/PNG, PDF scan) | Trung bình, phụ thuộc ảnh | OCR tiếng Việt chạy ngay trên điện thoại (Tesseract.js). Tải mô hình tiếng Việt một lần, mỗi ảnh mất khoảng 5–30 giây tùy máy. Ảnh mờ, nghiêng, nhiều dòng hàng thường phải sửa tay. |

**Luôn có bước người dùng xem lại và bấm xác nhận.** Chứng từ chưa xác nhận không được tính vào báo cáo chính thức.

**Tùy chọn, chỉ dùng khi bạn đồng ý:** AI của Google (Gemini, có gói miễn phí giới hạn lượt) đọc ảnh chụp tốt hơn. Đổi lại, ảnh hóa đơn được gửi lên máy chủ Google, và điều kiện gói miễn phí có thể thay đổi. Mặc định **không** dùng.

## 3. Thuế: cấu hình theo hiệu lực, không gán cứng

Phần mềm lưu **bảng thuế suất có ngày hiệu lực** và **cấu hình doanh nghiệp** (phương pháp tính VAT, kỳ kê khai, doanh thu năm trước). Mỗi chứng từ áp dụng mức thuế còn hiệu lực tại ngày lập. Các số thuế là **ước tính để quản lý**, không thay cho tờ khai và cần kế toán kiểm tra.

Quy định nạp sẵn (tôi đã tra cứu ngày 08/11/2026; bạn hoặc kế toán nên kiểm tra lại với văn bản gốc):

- **VAT 8% thay 10%** cho phần lớn hàng hóa, dịch vụ từ 01/07/2025 đến hết 31/12/2026, theo Nghị quyết 204/2025/QH15 và Nghị định 174/2025/NĐ-CP. Có danh mục loại trừ (ví dụ sản phẩm kim loại, bất động sản, viễn thông, tài chính…).
- **Khấu trừ VAT đầu vào:** hàng hóa, dịch vụ mua từ **5 triệu đồng** trở lên (đã gồm thuế) phải **thanh toán không dùng tiền mặt** mới được khấu trừ, theo Luật Thuế GTGT 48/2024/QH15 (hiệu lực 01/07/2025) và Nghị định 181/2025/NĐ-CP. Ngưỡng cũ là 20 triệu.
- **Thuế TNDN:** Luật 67/2025/QH15, hiệu lực 01/10/2025, áp dụng từ kỳ tính thuế 2025. Thuế suất phổ thông 20%; **15%** nếu tổng doanh thu năm trước không quá 3 tỷ; **17%** nếu từ trên 3 tỷ đến 50 tỷ. Không áp dụng mức ưu đãi trong một số trường hợp công ty có quan hệ liên kết.

Phần mềm tự kiểm tra từng chứng từ và **gợi ý** "đủ / chưa đủ điều kiện khấu trừ", "được trừ / không được trừ / chưa xác định" theo hồ sơ có sẵn: hóa đơn hợp lệ, chứng từ thanh toán không dùng tiền mặt, hợp đồng, biên bản nghiệm thu… **Người dùng là người quyết định cuối cùng.** Không mặc định có hóa đơn là được trừ, cũng không mặc định không hóa đơn là bị loại.

## 4. Nguyên tắc hạch toán (bắt buộc, áp dụng từ GĐ2–GĐ3)

1. **Chi phí** ghi nhận theo **hóa đơn hoặc chứng từ chi phí** (cơ sở dồn tích), **không** theo tiền đã chuyển.
2. **Tiền chuyển đi** (ủy nhiệm chi, lệnh chuyển tiền) là **dòng tiền và công nợ**. Một lần chuyển tiền có thể trả cho một hoặc nhiều hóa đơn; phần chưa ghép được hóa đơn là **đặt cọc / tạm ứng nhà cung cấp – chờ hóa đơn**. Khi hóa đơn về thì **ghép** vào, không ghi chi phí lần hai.
3. **Doanh thu** ghi nhận theo nguyên tắc chọn trong cấu hình (khuyến nghị: theo giá trị nghiệm thu được xác nhận từng đợt). **Tiền thu** từ chủ đầu tư (tạm ứng, thanh toán) là dòng tiền và công nợ phải thu.
4. Báo cáo tách riêng: **lợi nhuận kế toán**, **lợi nhuận dự kiến**, **lợi nhuận sau thuế dự kiến**, **dòng tiền thực thu – thực chi**.
5. Mỗi lần bấm **HẠCH TOÁN CÔNG TRÌNH** lưu một bản kết quả có ngày giờ, để đối chiếu về sau. Số liệu luôn tính lại từ dữ liệu gốc, không sửa tay.

## 5. Mô hình dữ liệu dự kiến cho GĐ2–GĐ4

| Bảng | Nội dung chính |
|---|---|
| `doi_tac` | Nhà cung cấp và chủ đầu tư: tên, mã số thuế, địa chỉ, tài khoản ngân hàng |
| `chung_tu` | Mọi chứng từ: mã chứng từ tự sinh, công trình, loại (hóa đơn VAT / ủy nhiệm chi / lệnh chuyển tiền / chi phí thủ công), ngày, đối tác, MST, số và ký hiệu hóa đơn, tiền trước thuế, thuế, tổng, **nhóm chi phí (7 nhóm)**, có hóa đơn VAT, khấu trừ VAT, được trừ TNDN, danh mục hồ sơ đi kèm, **trạng thái xác nhận**, nguồn (thủ công / XML / PDF / ảnh), tệp gốc |
| `chung_tu_dong` | Từng dòng hàng của hóa đơn: tên, đơn vị, khối lượng, đơn giá, thành tiền, thuế suất, tiền thuế; có thể nối với vật tư theo dự toán |
| `chuyen_tien` | Ủy nhiệm chi / lệnh chuyển tiền: ngày, số chứng từ, người chuyển, người nhận, tài khoản, ngân hàng, số tiền, nội dung, mục đích |
| `phan_bo_thanh_toan` | Ghép tiền chuyển với hóa đơn (nhiều–nhiều, cho phép trả một phần) |
| `hoa_don_ban_ra`, `nghiem_thu` | VAT đầu ra; giá trị nghiệm thu từng đợt (doanh thu) |
| `phat_sinh_hop_dong` | Phụ lục tăng / giảm giá trị hợp đồng |
| `du_toan_nhom` | Dự toán chi phí theo nhóm (vật tư, nhân công, máy, vận chuyển, khác) để cảnh báo vượt |
| `cau_hinh_thue` | Bảng thuế suất có hiệu lực, phương pháp tính thuế, loại hình doanh nghiệp, kỳ kê khai |
| `ket_qua_hach_toan` | Kết quả mỗi lần bấm Hạch toán (lưu lại, không ghi đè) |

**Chống trùng:** cùng MST người bán + ký hiệu + số hóa đơn thì **chặn**. Cùng MST + cùng số tiền + ngày gần nhau thì **cảnh báo**. Mọi sửa, xóa đều ghi nhật ký (đã có sẵn trong hệ thống).

## 6. Giới hạn của phương án miễn phí

| Hạng mục | Giới hạn | Cách xử lý |
|---|---|---|
| Cơ sở dữ liệu Supabase | 500 MB | Dữ liệu chữ rất nhẹ, đủ hàng trăm nghìn chứng từ. Bản sao lưu tự động trong hệ thống chiếm thêm chỗ, có thể giảm số bản giữ lại. |
| Kho tệp chứng từ | 1 GB | Ảnh được nén còn khoảng 200–300 KB; PDF hóa đơn 50–300 KB; XML vài KB. Ước tính khoảng 3.000–8.000 chứng từ có ảnh hoặc PDF. Hết chỗ thì phải dọn bớt hoặc trả phí; không tự nâng cấp. |
| Băng thông | 5 GB/tháng | Đủ cho vài người dùng thường xuyên |
| Tự tạm dừng | Sau 7 ngày không có truy cập | Lịch GitHub hằng ngày giữ cho dự án hoạt động |
| OCR ảnh chụp | Độ chính xác vừa phải | Ưu tiên XML và PDF; luôn có bước xác nhận |
| Google Drive | Tự động lưu cần đăng ký ứng dụng Google (miễn phí nhưng nhiều bước) | Trước mắt: tải tệp sao lưu rồi "Lưu vào Drive" bằng nút chia sẻ của Android |
| Tệp APK | Không cần Google Play | GĐ5 đóng gói APK cài trực tiếp (miễn phí). Muốn đưa lên Google Play thì mất phí đăng ký tài khoản nhà phát triển một lần. |
| Xuất PDF | Không tốn phí | In trực tiếp từ trình duyệt hoặc tạo PDF ngay trên máy |

## 7. Các giai đoạn và sản phẩm nhận được

| GĐ | Nội dung | Sản phẩm kiểm tra được |
|---|---|---|
| **1** | Cấu trúc dữ liệu, giao diện, quản lý công trình | **Đã xong** (mục 8) |
| 2 | Nhập chi phí thủ công 7 nhóm; tải chứng từ (XML → PDF → ảnh); đọc hóa đơn VAT nhiều dòng, ủy nhiệm chi, lệnh chuyển tiền; xác nhận; ghép thanh toán ↔ hóa đơn; chống trùng; kiểm tra hồ sơ | Tải hóa đơn XML hoặc PDF thật của bạn, xem phần mềm điền đúng từng dòng |
| 3 | Nút HẠCH TOÁN: doanh thu, chi phí, công nợ, VAT, TNDN, lợi nhuận; dự toán theo nhóm và cảnh báo vượt | Bảng hạch toán từng công trình, đối chiếu tay bằng bộ số mẫu |
| 4 | Trang tổng quan doanh nghiệp, biểu đồ, lọc tháng/quý/năm, 10 báo cáo Excel + PDF, sao lưu đầy đủ kèm ảnh/PDF (tệp ZIP) | Tệp Excel và PDF in được |
| 5 | Kiểm thử toàn bộ, tối ưu, đóng gói APK | Tệp APK cài trên điện thoại |

## 8. Kết quả GIAI ĐOẠN 1

**Đã làm** (tệp SQL `07_ke_toan_gd1_hop_dong_bao_hanh.sql` và giao diện):

- **5 trạng thái công trình:** Chuẩn bị, Đang thi công, Đã hoàn thành, Đang bảo hành, Đã kết thúc bảo hành. Giữ thêm "Tạm dừng" để không mất dữ liệu cũ.
- **Thông tin hợp đồng:** tên, địa điểm, chủ đầu tư, **mã số thuế chủ đầu tư** (kiểm tra 10 số hoặc 10-3 số), số hợp đồng, ngày ký, giá trị, thời gian thực hiện, ngày bắt đầu, ngày hoàn thành theo hợp đồng, **ngày hoàn thành thực tế**.
- **Tạm ứng:** nhập **tỷ lệ %**, phần mềm **tự tính số tiền tạm ứng theo hợp đồng**; số tiền tạm ứng thực nhận; ngày nhận.
- **Bàn giao và bảo hành:**
  - Ngày ký biên bản nghiệm thu bàn giao, **giá trị quyết toán**.
  - **Tỷ lệ bảo hành %**, phần mềm **tự tính tiền bảo hành**.
  - Ngày bắt đầu bảo hành (để trống thì lấy ngày ký biên bản), thời hạn (tháng), **ngày hoàn thành bảo hành tự tính** (đúng cả cuối tháng và năm nhuận).
  - Trạng thái giải ngân, tiền bảo hành đã hoàn trả, **tiền đang bị giữ lại tự tính**.
- **Sửa giá trị hợp đồng:** mọi số tính từ tỷ lệ tự đổi theo. **Dữ liệu thanh toán và tạm ứng thực nhận không bị đụng tới** (các số tính không lưu vào cơ sở dữ liệu).
- **Tiền đã thu và chưa thanh toán:**
  - Tiền đã thu = tạm ứng thực nhận + các lần thanh toán.
  - **Chưa thanh toán** = (giá trị quyết toán nếu đã có, nếu chưa thì giá trị hợp đồng) − tạm ứng − các lần thanh toán.
- **Danh sách công trình:** mỗi công trình là một thẻ với **giá trị hợp đồng, tổng chi phí, tiền đã thu, tiến độ thực hiện, cảnh báo tài chính**. Lọc theo tình trạng, tìm theo cả số hợp đồng.
- **Cảnh báo mới ở trang chính:** **bảo hành sắp hết hạn** (≤ 30 ngày hoặc đã quá hạn), kèm tiền bảo hành còn bị giữ để đi thu hồi. Công trình đã xong thi công không còn bị cảnh báo hết hạn hợp đồng và cảnh báo chi phí.
- **Phân quyền:** chỉ Admin sửa các thông tin trên (kiểm soát ở cơ sở dữ liệu). Sao lưu và phục hồi gồm đủ các trường mới, vẫn phục hồi được tệp sao lưu cũ.

**Chưa có trong GĐ1, sẽ làm ở GĐ3:** lợi nhuận dự kiến trên thẻ công trình. Đây là số chỉ tính đúng được khi đã có doanh thu, chi phí hóa đơn và thuế, nên tôi không hiển thị số tạm.

**Kiểm thử:**
- Cơ sở dữ liệu: 219 kiểm tra.
- Chạy các tệp SQL theo mọi thứ tự: đạt.
- Hàm tính toán: 26 kiểm tra.
- Trình duyệt đầu–cuối: 176 kiểm tra.
- Service worker thông báo: 8 kiểm tra.
- Tất cả đạt, 0 lỗi.
