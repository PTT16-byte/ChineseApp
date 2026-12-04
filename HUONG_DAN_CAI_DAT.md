# HƯỚNG DẪN CÀI ĐẶT & CHẠY DỰ ÁN TỪ A–Z (DÀNH CHO NGƯỜI KHÔNG BIẾT CODE)

Tài liệu này hướng dẫn từng bước để đưa toàn bộ hệ thống **Ứng dụng Học Tiếng Trung (Android + Backend FastAPI + Database PostgreSQL)** hoạt động hoàn chỉnh trên một máy tính Windows / macOS / Linux mới.

> **Điểm tiện lợi nhất:** Dự án đã được đóng gói hoàn toàn bằng **Docker**. Bạn **KHÔNG cần cài Python, KHÔNG cần cài PostgreSQL, KHÔNG cần cài Flutter hay Android Studio** — chỉ cần cài duy nhất **Docker Desktop**!

---

## 0. Chuẩn bị phần mềm (chỉ làm 1 lần trên máy mới)

1. Tải và cài đặt **Docker Desktop**: https://www.docker.com/products/docker-desktop/
2. Sau khi cài xong, mở **Docker Desktop** lên và chờ góc dưới bên trái hiện màu **xanh lá (Engine running)**.
3. Giải nén file `.zip` dự án vào một thư mục dễ nhớ, ví dụ: `D:\chinese_app` (tránh đặt tên thư mục có dấu tiếng Việt).

---

## 1. Cấu trúc thư mục dự án

```text
chinese_app/
├── docker-compose.yml       # File chạy tự động Database PostgreSQL + Backend API + Cloudflare Tunnel
├── .env.example             # File cấu hình mẫu (copy thành .env để dùng)
├── HUONG_DAN_CAI_DAT.md     # Chính là file hướng dẫn này
├── REBUILD_SPEC.md          # Tài liệu đặc tả chức năng & giao diện 1:1
├── backend/                 # Mã nguồn Server API (FastAPI + Python)
│   ├── app/                 # Code xử lý API, Auth, SRS, AI Chat, Games...
│   ├── data_raw/            # Dữ liệu gốc: 4,997 từ HSK 1-6 + 9,574 chữ Hán SVG (Make Me a Hanzi)
│   └── scripts/             # Script nạp toàn bộ dữ liệu vào PostgreSQL
└── mobile/                  # Mã nguồn App Android (Flutter)
    ├── lib/                 # Giao diện & logic ứng dụng
    ├── assets/sfx/          # Âm thanh phản hồi (Đúng / Sai / Hoàn thành / Mở rương)
    └── android/app/
        └── release-keystore.jks  # Chữ ký APK cố định (giữ nguyên SHA-1 cho Google Login)
```

---

## 2. Bước 1 — Tạo file cấu hình `.env`

1. Mở thư mục `chinese_app`.
2. Copy file **`.env.example`** và đổi tên bản copy thành **`.env`** (chú ý có dấu chấm ở đầu).
3. Mở file `.env` bằng Notepad (hoặc VS Code) và chỉnh sửa:

```env
# 1. Tài khoản Database PostgreSQL (nên đổi mật khẩu nếu chạy public)
POSTGRES_USER=chapp
POSTGRES_PASSWORD=chapp_secret_change_me
POSTGRES_DB=chinese_app

# 2. Khóa bí mật đăng nhập JWT (nên đổi thành chuỗi chữ/số ngẫu nhiên dài 64 ký tự)
JWT_SECRET=thay_bang_chuoi_ngau_nhien_dai_64_ky_tu_o_day
JWT_ACCESS_EXPIRE_MINUTES=60
JWT_REFRESH_EXPIRE_DAYS=30
AUTO_SEED_HSK1=true

# 3. (Tùy chọn) Gắn tên miền riêng bằng Cloudflare Tunnel
CLOUDFLARE_TUNNEL_TOKEN=

# 4. (Tùy chọn) Gắn AI Chatbot thật (OpenAI / Gemini / DeepSeek / OpenRouter / Ollama)
# Để trống LLM_API_KEY thì app vẫn chạy bình thường bằng bộ kịch bản AI nội bộ miễn phí.
LLM_BASE_URL=https://api.openai.com/v1
LLM_API_KEY=
LLM_MODEL=gpt-4o-mini
LLM_TIMEOUT_SECONDS=20

# 5. (Tùy chọn) Đăng nhập bằng Google (dán Web Application Client ID từ Google Cloud Console)
GOOGLE_CLIENT_ID=
```

4. Lưu file `.env` lại (`Ctrl + S`).

---

## 3. Bước 2 — Khởi chạy Database PostgreSQL & Server API bằng Docker

1. Mở **PowerShell** (trên Windows: nhấn chuột phải vào khoảng trống trong thư mục `chinese_app` -> chọn **Open in Terminal** hoặc mở PowerShell rồi gõ `cd D:\chinese_app`).
2. Chạy lệnh sau để Docker tự tải PostgreSQL 16, dựng Server API và khởi chạy:

```powershell
docker compose up -d --build
```

3. Chờ khoảng 30–60 giây cho lần chạy đầu tiên. Kiểm tra xem 2 container đã lên xanh chưa:

```powershell
docker compose ps
```
Bạn sẽ thấy cả `chinese_app_db` (healthy) và `chinese_app_api` (running).

4. Mở trình duyệt web vào địa chỉ:
   - **Kiểm tra trạng thái:** `http://localhost:8000/health` (hiện `{"status":"ok",...}` là thành công!)
   - **Tài liệu API tương tác (Swagger):** `http://localhost:8000/docs`

> **Lưu ý về Database PostgreSQL:**
> - Toàn bộ bảng (Users, Courses, Units, Lessons, Questions, Vocab, Hanzi, SRS, Comments, Mistakes...) được tự động tạo ngay khi `chinese_app_api` khởi động lần đầu.
> - Nếu bạn muốn dùng phần mềm như **DBeaver / pgAdmin** để xem trực tiếp dữ liệu trong PostgreSQL:
>   - Host: `127.0.0.1`
>   - Port: `15432`
>   - Database: `chinese_app` (theo `.env`)
>   - User / Password: theo `POSTGRES_USER` / `POSTGRES_PASSWORD` trong `.env`.

---

## 4. Bước 3 — Nạp đầy đủ Dữ liệu (4,997 từ HSK 1–6 & 9,574 chữ Hán SVG)

Mặc định khi vừa bật lên, hệ thống chỉ tự nạp sẵn HSK 1 cơ bản. Để nạp **toàn bộ khóa học HSK 1–6 (336 Chương, 999 bài học, 4,026 câu hỏi), 4,997 từ vựng và 9,574 chữ Hán kèm nét viết SVG**, chạy đúng 1 lệnh sau trong PowerShell:

```powershell
docker exec -it chinese_app_api python /app/scripts/import_full_datasets.py
```

Chờ khoảng 15–30 giây đến khi chạy xong. Sau đó mở trình duyệt vào:
`http://localhost:8000/v1/stats/db`

Nếu thấy kết quả tương tự như dưới là **Database đã đầy đủ 100%**:
- `courses`: `6` (HSK 1 -> HSK 6)
- `units`: `336`
- `lessons`: `999`
- `vocab_total`: `4997`
- `hanzi_total`: `9574`

---

## 5. Bước 4 — Gắn Tên miền riêng (để điện thoại truy cập từ mọi nơi)

Để điện thoại dùng 4G/Wi-Fi ngoài mạng nhà vẫn kết nối được tới máy chủ của bạn (có sẵn HTTPS bảo mật, không cần mở port router):

1. Truy cập **Cloudflare Zero Trust**: https://one.dash.cloudflare.com/
2. Vào **Networks -> Tunnels -> Create a tunnel -> Cloudflared** -> đặt tên (ví dụ `chinese-app`).
3. Copy đoạn mã **Token** (chỉ copy chuỗi dài sau chữ `--token`) và dán vào dòng `CLOUDFLARE_TUNNEL_TOKEN=...` trong file `.env`.
4. Ở tab **Public Hostname** trên Cloudflare, thêm 1 hostname:
   - Subdomain / Domain: ví dụ `api.tenmiencuaban.com`
   - Service Type: `HTTP`
   - URL: `api:8000`
5. Lưu lại, rồi chạy lệnh sau trên máy tính:

```powershell
docker compose --profile tunnel up -d
```

6. Kiểm tra bằng trình duyệt: `https://api.tenmiencuaban.com/health` -> hiện `{"status":"ok"}` là thành công!

---

## 6. Bước 5 — Đổi Domain cho App Android & Build file `.apk` (bằng Docker)

### 6.1. Đổi địa chỉ Server mặc định trong App (nếu bạn dùng domain mới)
Mở file `mobile/lib/config/api_config.dart`, sửa dòng 6 thành domain của bạn:
```dart
static const String defaultBaseUrl = 'https://api.tenmiencuaban.com';
```
*(Lưu ý: ngay cả khi không sửa dòng này, bạn vẫn có thể đổi Server URL trực tiếp trong app ở tab **Tôi -> Cài đặt**).*

### 6.2. Build ra file cài đặt `app-release.apk` (KHÔNG cần cài Flutter / Android Studio)
Mở PowerShell tại thư mục `chinese_app` và chạy đúng 1 lệnh Docker sau (thay `D:\chinese_app` bằng đường dẫn thư mục thật trên máy bạn):

```powershell
docker run --rm -v "D:\chinese_app\mobile:/app" -v hc_gradle_cache:/root/.gradle -w /app ghcr.io/cirruslabs/flutter:3.32.0 bash -lc "rm -f android/local.properties && flutter pub get && flutter build apk --release"
```

- Lần đầu tiên Docker sẽ tải image Flutter (~3–5 phút), các lần sau chỉ mất ~3 phút.
- Khi xong, file cài đặt Android nằm tại:
  `mobile\build\app\outputs\flutter-apk\app-release.apk`
- Copy file `.apk` này sang điện thoại Android và bấm cài đặt là dùng ngay!

---

## 7. Bước 6 — Bật Đăng nhập bằng Google (tùy chọn)

Dự án đã tích hợp sẵn file chữ ký cố định `mobile/android/app/release-keystore.jks` với mã vân tay cố định vĩnh viễn:
- **Package name:** `click.codexhub.chinese_app`
- **SHA-1 cố định:** `8A:9C:96:85:17:BF:4E:E0:11:33:40:5B:F7:85:04:B8:25:43:0F:C1`

Cách bật trên **Google Cloud Console** (https://console.cloud.google.com/apis/credentials):
1. Tạo **OAuth client ID -> Android**: điền Package name và SHA-1 ở trên -> bấm **Create**.
2. Tạo thêm **OAuth client ID -> Web application** -> copy mã `xxxx.apps.googleusercontent.com` dán vào `GOOGLE_CLIENT_ID=` trong file `.env`.
3. Ở mục **OAuth consent screen / Audience**: nếu đang ở chế độ *Testing*, thêm các email Gmail cần test vào mục **Test users**.
4. Restart lại container API để nhận cấu hình mới:
   ```powershell
   docker compose up -d api
   ```

---

## 8. Các lệnh vận hành & Xử lý lỗi thường gặp

| Tình huống | Lệnh chạy trong PowerShell (tại thư mục `chinese_app`) |
| :--- | :--- |
| **Tắt toàn bộ server** | `docker compose down` |
| **Bật lại server sau khi sửa `.env`** | `docker compose up -d api` |
| **Cập nhật lại code Backend sau khi chỉnh sửa** | `docker compose up -d --build api` |
| **Xem log lỗi của Backend API** | `docker logs chinese_app_api --tail 50` |
| **Sao lưu Database PostgreSQL ra file `.sql`** | `docker exec chinese_app_db pg_dump -U chapp chinese_app > backup.sql` |
| **Khôi phục Database từ file `backup.sql`** | `Get-Content backup.sql \| docker exec -i chinese_app_db psql -U chapp chinese_app` |
| **Xóa trắng Database làm lại từ đầu** | `docker compose down -v` rồi chạy lại Bước 2 & Bước 3 |

- **Lỗi không cài đè được APK trên điện thoại:** Gỡ cài đặt bản app cũ trên điện thoại trước rồi mới cài bản APK mới.
- **Lỗi `port 8000 already in use`:** Có phần mềm khác đang chiếm cổng 8000 -> đổi `"8000:8000"` trong `docker-compose.yml` thành `"8080:8000"` rồi chạy lại `docker compose up -d`.
