# Chinese Learning App (Offline-First Flutter Android + FastAPI + PostgreSQL Docker)

Kiến trúc sạch từ đầu:

- **Backend (`backend/`)**: FastAPI + SQLAlchemy 2.0 + PostgreSQL 16 (Auth JWT Guest/Email, HSK1 Curriculum, SM-2 SRS, Offline Sync Queue Push/Pull, Billing Entitlement).
- **Mobile (`mobile/`)**: Flutter Android Offline-First (SQLite `sqflite`, tự động lưu tiến độ khi mất mạng & đồng bộ khi có mạng, luyện viết chữ Hán trên lưới điền tự `CustomPainter`).

## 1. Chạy Backend bằng Docker (Windows)

```powershell
cd "f:\hello chinese\chinese_app"
copy .env.example .env
docker compose up -d --build
```

Kiểm tra Swagger API tại: `http://localhost:8000/docs`

### Gắn Domain online miễn phí qua Cloudflare Tunnel (không mở port router, không lộ PostgreSQL)

1. Vào **Cloudflare Zero Trust -> Networks -> Tunnels -> Create Tunnel**.
2. Copy `CLOUDFLARE_TUNNEL_TOKEN` dán vào file `.env`.
3. Trong Public Hostname trên Cloudflare, trỏ `api.yourdomain.com` -> `http://api:8000`.
4. Chạy:

### Gắn Domain `hellochinese.codexhub.click` qua Cloudflare Tunnel (đã cấu hình sẵn)

- DNS CNAME `hellochinese.codexhub.click` đã trỏ vào tunnel `8d0b036e-307a-49eb-94e6-b4d1f5db5e93`.
- Ingress `hellochinese.codexhub.click -> http://127.0.0.1:8000` đã được ghi vào `C:\Users\Admin\.cloudflared\config.yml`.
- Chạy **PowerShell (Run as Administrator)** 1 lần để nạp lại service:

```powershell
docker compose --profile tunnel up -d
Restart-Service cloudflared
```

## 2. Chạy Test Backend (dưới 10 giây)

```powershell
cd "f:\hello chinese\chinese_app\backend"
python -m pytest -v
```

## 3. Build & Chạy Flutter App trên Android

*(Cần cài Flutter SDK + Android Studio trên Windows)*

```powershell
cd "f:\hello chinese\chinese_app\mobile"
flutter create . --platforms=android
flutter pub get
flutter run
# Build APK release:
flutter build apk --release
E:\flutter_windows_3.32.0-stable\flutter\bin\flutter.bat pub get
E:\flutter_windows_3.32.0-stable\flutter\bin\flutter.bat build apk --release
```

- Mở tab **Sync** trong app để trỏ sang `http://10.0.2.2:8000` (Emulator) hoặc `https://api.yourdomain.com` (Cloudflare Tunnel).
- App đã trỏ mặc định về `https://hellochinese.codexhub.click` (đổi được ngay trong tab **Sync**).
