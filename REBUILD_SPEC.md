# Đặc tả Dựng lại 1:1 — Chinese Learning App (Parity với HelloChinese v7.11.18)

Tài liệu này map **toàn bộ 224 màn hình (`Activity`), 36 dạng câu hỏi bài học, 9 mini-game, hệ thống màu sắc Light/Dark mode, và 14 phân hệ chức năng** đã trích xuất `[VERIFIED]` từ bản dump `com.hellochinese` (`versionCode=420`), làm bản thiết kế chuẩn để dựng lại 100% trên **Flutter (Android) + FastAPI + PostgreSQL**.

> **Nguyên tắc dựng lại**: Giữ nguyên **100% bố cục trang, luồng điều hướng, bảng màu, trạng thái tương tác** cho từng màn hình; toàn bộ code, tên gói (`click.codexhub.chinese_app`), tài nguyên minh họa và nội dung giáo trình được xây mới sạch bản quyền.

---

## 1. Hệ thống Giao diện & Design Tokens (1:1 Light & Dark Mode)

Trích xuất trực tiếp từ `res/values/colors.xml` của app gốc:

| Token | Light Mode | Dark Mode | Ứng dụng trên UI |
| :--- | :---: | :---: | :--- |
| **Primary / Brand Green** | `#00D592` | `#00D592` | Nút chính, thanh tiến độ, tab active, highlight đúng |
| **Primary Dark Green** | `#00AF78` | `#00AF78` | Viền đáy nút 3D (pressed depth), nút CTA đậm |
| **Holo Green (Soft BG)** | `#CDF7EA` | `#175743` | Nền đáp án đúng, thẻ Flashcard xanh, nút phụ |
| **Question Green BG** | `#E2FDF5` | `#154335` | Panel kết quả đúng dưới đáy màn hình làm bài |
| **Error / Wrong Red** | `#E24646` | `#7F2828` | Đáp án sai, cảnh báo, mất mạng/streak |
| **Error Soft BG** | `#FBDFDF` / `#FFE9E9` | `#582C2C` / `#402323` | Panel kết quả sai dưới đáy màn hình làm bài |
| **VIP / Premium Gold** | `#FFE600` | `#FFE600` | Badge VIP, nút nâng cấp Premium, vương miện |
| **VIP Dark Yellow** | `#ECC900` / `#FFC611` | `#635C17` | Viền nút VIP, sao Legendary |
| **Surface / Background** | `#FFFFFF` / `#F6F6F6` | `#161618` / `#181818` | Nền trang chính, nền danh sách |
| **Card / Section Surface** | `#FFFFFF` / `#F0F0F0` | `#252525` / `#303030` | Thẻ bài học, ô Pinyin, khung nhập liệu |
| **Text Primary** | `#222222` | `#FFFFFF` | Tiêu đề, chữ Hán chính |
| **Bottom Tab Bar BG** | `#FFFFFF` | `#222222` | Thanh điều hướng dưới cùng |
| **Red Dot Notification** | `#FA0000` | `#FA0000` | Chấm đỏ nhiệm vụ ngày / tin nhắn mới |

### Quy chuẩn Thành phần UI cốt lõi (bắt buộc giống 1:1)
1. **Nút 3D Tactile**: Bo góc `12–16dp`, có viền đáy dày `4dp` màu đậm hơn (`#00AF78` dưới `#00D592`), nhấn xuống lún `3dp`.
2. **Header màn hình Học**: Góc trái chọn Khóa học (`HSK1 / Main / Character`), giữa/phải gồm **Streak (ngọn lửa + số ngày)**, **Coin/Xu**, **Chuông thông báo / VIP badge**.
3. **Popup Kết quả câu hỏi (Bottom Sheet)**: Trượt từ đáy lên — nền `#E2FDF5` (đúng) hoặc `#FFE9E9` (sai), hiện giải thích ngữ pháp/từ vựng + nút Báo lỗi / Thảo luận (`Comments`) + nút **Tiếp tục** full-width.
4. **Hỗ trợ Dark Mode toàn bộ màn hình** + tùy chỉnh hiển thị **Giản thể / Phồn thể**, **Bật/Tắt Pinyin**, **Cỡ chữ Hán**, **Tốc độ phát âm thanh** (`AudioSpeedSetting`).

---

## 2. Đặc tả chi tiết 14 Phân hệ & Toàn bộ 224 Màn hình

### Phân hệ 1: Splash, Onboarding, Auth & Chọn Khóa học (16 màn)
| # | Màn hình gốc (`com.hellochinese.ui.*`) | Mô tả chức năng & UI cần dựng 1:1 |
| :-: | :--- | :--- |
| 1 | `SplashActivity` | Màn khởi động logo + kiểm tra phiên đăng nhập & version DB local |
| 2 | `PreLoadActivity` | Tải cấu hình `/v1/app_configs`, khởi tạo Billing, đồng bộ nền |
| 3 | `PreLoginActivity` | Màn chào mừng chọn "Bắt đầu học ngay (Guest)" hoặc "Đã có tài khoản" |
| 4 | `AccountSelectActivity` | Chọn phương thức đăng nhập (Email / Google / Guest) |
| 5 | `AccountPathSelectActivity` | Khảo sát mục tiêu học & trình độ (Mới bắt đầu / Đã biết cơ bản -> làm bài kiểm tra đầu vào) |
| 6 | `LoginActivity` | Form đăng nhập Email + Mật khẩu + Google Sign-In |
| 7 | `SignUpActivity` | Form đăng ký tài khoản mới + nâng cấp từ tài khoản Guest |
| 8 | `ForgotPassword1Activity` | Nhập Email nhận mã khôi phục mật khẩu |
| 9 | `ForgotPassword2Activity` | Nhập mã OTP + đặt mật khẩu mới |
| 10 | `InAppForgotPasswordActivity` | Đổi/quên mật khẩu ngay khi đang đăng nhập trong app |
| 11 | `ChangeCourseActivity` | Chọn đổi khóa học (New HSK, Main Course, Old Course) & ngôn ngữ giải thích |
| 12 | `IntroductLessonActivity` | Bài giới thiệu tương tác đầu tiên cho user mới |
| 13 | `BadgeAndDailyGoalActivity` | Chọn mục tiêu học hàng ngày (5 / 10 / 15 / 20 phút) |
| 14 | `BadgeRewardActivity` | Popup chúc mừng nhận huy hiệu mới |
| 15 | `CalendarActivity` | Lịch học theo tháng đánh dấu ngày có streak & ngày dùng Streak Freeze |
| 16 | `HomeActivity` | **Khung điều hướng chính (Bottom Navigation Bar)** chứa các tab: **Học (`HomeFragment`)**, **Đọc/Nghe (`ImmerseMainPageFragment` / Stories)**, **Ôn tập (`Review`)**, **Tôi (`Profile`)** |

---

### Phân hệ 2: Lộ trình Học chính (Course Path, HC3, SkillPie, Shortcut) (11 màn)
| # | Màn hình gốc | Mô tả chức năng & UI cần dựng 1:1 |
| :-: | :--- | :--- |
| 1 | `HomeFragment` | Cây lộ trình uốn lượn chia theo **Section (A1/A2/B1/B2)** -> **Unit** -> các nút tròn **Lesson / Story / Speaking / Review / Game / Chest**; hiện vòng tròn tiến độ & khóa VIP |
| 2 | `HC3L12AndP12IntroPageActivity` | Màn giới thiệu trước bài học mới (từ vựng & mục tiêu bài) |
| 3 | `HC3L3AndP3IntroPageActivity` | Màn giới thiệu chặng ôn/thử thách |
| 4 | `HC3LegendIntroActivity` | Màn giới thiệu chế độ **Huyền thoại (Legendary)** cho unit đã hoàn thành (nút màu vàng gold) |
| 5 | `HC3ShortCutIntroActivity` | Màn giới thiệu **Kiểm tra nhảy cóc (Shortcut/Test Out)** vượt qua nguyên Section/Unit |
| 6 | `SceneIntroActivity` | Màn giới thiệu bài học tình huống thực tế |
| 7 | `AllGameActivity` | Cổng vào tổng hợp các mini-game từ màn Home |
| 8 | `LoveHCActivity` | Popup đánh giá app / theo dõi mạng xã hội |
| 9 | `AllSkillPieActivity` | Biểu đồ tròn tổng hợp 4 kỹ năng (Nghe - Nói - Đọc - Viết) |
| 10 | `SkillPieDetailActivity` | Chi tiết điểm từng kỹ năng theo từng Unit |
| 11 | `HC3TTActivity` / `HC3TTCollectionActivity` | Bài giảng ngắn Teacher Talk gắn trong cây lộ trình + bộ sưu tập đã lưu |

---

### Phân hệ 3: Lesson Player & Toàn bộ 36 Dạng Câu hỏi (`lesson.*`) (33 màn + 36 dạng câu hỏi)

#### A. Các loại màn hình bài học (33 Activities)
- **Bài học chuẩn & HC3**: `HC3BaseLessonActivity`, `HC3LessonActivity`, `NormalLessonActivity`, `HSKLessonActivity`, `HSKLessonListActivity`, `LessonListActivity`
- **Thử thách & Nhảy cóc**: `HC3LessonChallengeActivity`, `HC3ShortCutActivity`, `ShortCutActivity`, `ShortCutPrepareActivity`, `ShortCutFinishActivity`
- **Nói & Hội thoại**: `HC3SpeakingLessonActivity`, `HC3SpeakingFinishActivity`, `SpeakingLessonActivity`, `SpeakingFinishActivity`, `DialogLessonActivity`, `DialogLessonRolePlayActivity`, `ReadingPracticeActivity`
- **Ngữ pháp & Video**: `GrammarLessonActivity`, `GrammarLessonListActivity`, `GrammarLessonVideoActivity`, `HC3VideoReviewActivity`, `TipsAndNotesActivity`, `PianwuDetailActivity`, `TeacherTalkLessonActivity`
- **Ôn tập & Tiện ích trong bài**: `HC3ReviewActivity`, `AIReviewActivity`, `ReviewEndlessActivity`, `PronacationListActivity`, `QuestionFAQActivity`, `WidgetPitchActivity`, `ToneLessonFinishActivity`, `StreakBadgeRewardActivity`
- **Màn kết thúc bài (`ending.*`, 4 màn)**: `GeneralEndingActivity`, `EndingListActivity`, `EndingSpActivity`, `EndingSpRecyclerViewActivity` (hiện tổng XP, độ chính xác, thời gian, tiến độ Daily Quest, Streak animation Lottie).

#### B. Đủ 36 Dạng câu hỏi tương tác bắt buộc dựng (`com.hellochinese.lesson.fragment.*`)
| Nhóm | Mã Fragment gốc | Cơ chế tương tác UI |
| :--- | :--- | :--- |
| **Thẻ kiến thức mới** | `Q201WordCard`, `Q202GrammarCard` | Thẻ giới thiệu từ mới (chữ Hán, Pinyin, nghĩa, audio chậm/thường) & thẻ giải thích cấu trúc ngữ pháp |
| **Chọn ảnh / Từ** | `Q6ImageSelect`, `Q8WordSelect`, `Q23WordSelect`, `Q41WordSelect`, `Q48WordSelect`, `Q103WordSelect`, `Q104WordSelect` | Chọn 1 trong 4 ảnh minh họa hoặc 4 thẻ chữ Hán/Pinyin/nghĩa tương ứng |
| **Ghép câu / Thẻ từ** | `Q19Label`, `Q20Label`, `Q26TapWordLabel`, `Q31DialogLabel`, `Q40DeleteLabel`, `Q105Label` | Bấm chọn các khối từ xếp thành câu đúng; chạm vào từ sai; xóa từ thừa (`Q40Delete`) |
| **Nghe hiểu** | `Q28ListeningSelect`, `Q49ListeningSelect` | Phát audio tốc độ thường + rùa (chậm), chọn đáp án đúng |
| **Nói & Phát âm** | `Q27ListeningAndSpeaking`, `Q30SpeakLabel`, `Q36Speaking` | Giữ micro đọc theo mẫu -> hiển thị sóng âm -> tô màu từng chữ đúng (xanh) / sai (đỏ) theo điểm phát âm |
| **Hội thoại** | `Q24DialogSelect` | Giao diện khung chat 2 nhân vật, chọn câu trả lời phù hợp ngữ cảnh |
| **Video người bản xứ** | `Q42VideoWordSelect`, `Q43VideoTransSelect`, `Q44VideoLabel`, `Q45VideoDialogLabel` | Video ngắn người bản xứ nói (loop + phụ đề ẩn/hiện) kết hợp chọn từ/dịch/ghép câu |
| **Dịch câu** | `Q17TransSenSelect`, `Q18SenSelect` | Chọn bản dịch câu đúng hoặc hoàn thiện câu dịch |
| **Nhập liệu / Gõ chữ** | `Q11InputWithImage`, `Q47Input`, `Q50LabelInput`, `Q101Input` | Bàn phím gõ Pinyin hoặc chữ Hán điền vào chỗ trống |
| **Nối cặp / Lật / Trượt** | `Q46Matching`, `Q106Flip`, `Q107Slip` | Nối 2 cột Hán tự - Nghĩa/Pinyin; lật thẻ ghi nhớ; vuốt trái/phải Đúng/Sai |
| **Viết chữ Hán** | `WriteHanziFragment` | Ô điền tự 田字格, hiện nét mẫu động, bắt người dùng tô đúng thứ tự nét |

---

### Phân hệ 4: Pinyin & Thanh điệu (`pinyin.*`, `tonelesson.*`) (5 màn)
| # | Màn hình gốc | Chức năng & UI |
| :-: | :--- | :--- |
| 1 | `PyMainActivity` | **Bảng Pinyin tương tác đầy đủ** (Thanh mẫu x Vận mẫu), chạm ô bất kỳ phát âm thanh + hiện 4 thanh điệu |
| 2 | `PLessonListActivity` | Danh sách bài học Pinyin theo nhóm âm khó (z/c/s, zh/ch/sh, j/q/x...) |
| 3 | `FinalActivity` | Màn tổng kết bài học Pinyin |
| 4 | `ToneLessonListActivity` | Danh sách bài luyện 4 thanh điệu + biến điệu (thanh 3 + thanh 3, 不, 一) |
| 5 | `ToneLessonActivity` | Bài tập vẽ/nhận diện đường cong cao độ thanh điệu (pitch contour) + truyện tranh minh họa |

---

### Phân hệ 5: Học Chữ Hán & Chiết tự (`charlesson.*`) (21 màn)
| Nhóm | Màn hình gốc | Chức năng & UI |
| :--- | :--- | :--- |
| **Cổng chính & Sách từ** | `CharLessonMainActivity`, `CharLessonIntroActivity`, `BookSelectActivity`, `BookAllWordActivity`, `StarWordActivity` | Chọn giáo trình chữ Hán (HSK1–6), xem toàn bộ danh sách chữ, đánh dấu sao từ khó |
| **Học & Chiết tự** | `CharLessonActivity`, `HC3CharLessonActivity`, `CharLessonStudyActivity`, `CharLessonDetailActivity`, `CharComponentDetailActivity` | Phân tích cấu trúc bộ thủ (`⿰`, `⿱`), ý nghĩa từng thành phần, hoạt ảnh thứ tự nét viết |
| **Luyện tập đa chế độ** | `CharWritingActivity`, `FastWritingActivity`, `FlashListeningActivity`, `TypingActivity`, `CharLessonReviewActivity`, `AdditionalPracticeActivity` | Viết nét chuẩn, viết nhanh tính giờ, nghe nhanh chọn chữ, tập gõ Pinyin -> Hán tự |
| **Tổng kết** | `CharLessonFinishActivity`, `CharLessonPractiseFinishActivity`, `CharLessonEndingSPActivity`, `CharBookTaskFinishActivity`, `HC3CharPracticeFinishActivity` | Thống kê số chữ nắm vững, nét sai hay gặp |

---

### Phân hệ 6: Immerse — Video, Podcast & Lộ trình nghe nói (`immerse.*`) (20 màn)
| Nhóm | Màn hình gốc | Chức năng & UI |
| :--- | :--- | :--- |
| **Trang chủ & Khám phá** | `ImmerseMainPageFragment`, `ImmerseFragment`, `CategoriesListActivity`, `CategoryLessonActivity`, `AllLevelsLessonListActivity`, `ImmerseFreeLessonsActivity`, `ImmerseNewLessonsActivity`, `ImmerseRecentlyLessonsActivity`, `ImmerseStarredListFragment` | Banner nổi bật, lọc theo trình độ (Beginner -> Intermediate), danh mục chủ đề, bài miễn phí/mới/đã lưu/vừa học |
| **Trình phát Học** | `ImmerseLessonActivity`, `WatchVideoActivity`, `AudioClassActivity`, `DialogActivity`, `ImmerseRolePlayActivity`, `RolePlayFinishActivity` | Xem video/nghe podcast có phụ đề đồng bộ từng câu (bấm từng từ tra nghĩa ngay), đóng vai lồng tiếng (RolePlay) |
| **Bài tập đi kèm** | `ImmerseListeningExerciseActivity`, `ImmerseTransExerciseActivity`, `ImmerseKeyPointsActivity`, `KtImmerseGrammarReviewActivity`, `ImmerseResourceWordDetailActivity`, `ImmerseResourceGrammarDetailActivity` | Bài tập nghe hiểu, dịch câu, điểm ngữ pháp & từ vựng trọng tâm của tập |
| **Kế hoạch tuần** | `WeeklyPlanActivity`, `WeeklyPlanFormulationActivity`, `WeeklyPlanLessonListActivity` | Lập kế hoạch học Immerse mỗi tuần theo trình độ và theo dõi tiến độ hoàn thành |

---

### Phân hệ 7: HSK Reading & Truyện đọc phân cấp (`hskreading.*`, `reading.*`) (25 màn)
| Nhóm | Màn hình gốc | Chức năng & UI |
| :--- | :--- | :--- |
| **Thư viện Đọc** | `HSKLevelListActivity`, `HSKCategoryListActivity`, `HSKFilterActivity`, `HSKSearchActivity`, `HSKFreeStoryActivity`, `HSKLastestActivity`, `PopularActivity`, `HSKColletcionActivity`, `CollectionStoryActivity`, `ChapterStoryActivity`, `BookMarkActivity`, `HSKHistoryActivity`, `StaffListActivity` | Lọc truyện theo cấp HSK 1–6, thể loại, bộ sưu tập, truyện nhiều chương, lịch sử đọc, đánh dấu trang |
| **Trình đọc & AI** | `ReadingActivity`, `TopicReadingActivity`, `HC3ReadingIntroActivity`, `AIDetailActivity`, `HSKResourceWordDetailActivity`, `HSKMultipleWordDetailActivity` | Đọc truyện có audio đọc theo câu, chạm từ hiện popup từ điển + HSK level + lưu vào SRS; nút **Phân tích câu bằng AI** (`AIDetailActivity`) |
| **Kiểm tra & Tổng kết** | `ReadingQuizActivity`, `ReadingReportActivity`, `ReadingSummaryActivity`, `HSKSelectedReviewsActivity`, `PremiumWordsListActivity`, `PremiumGrammarListActivity` | Câu hỏi đọc hiểu cuối bài, báo cáo tốc độ đọc & % từ mới, danh sách từ vựng/ngữ pháp trong bài |

---

### Phân hệ 8: AI Chat, Teacher Talk & Scene (`aichat.*`, `tt.*`, `scene.*`) (6 màn)
- `AIChatActivity` + `AIChatFinishActivity`: Trò chuyện nhập vai bằng giọng nói/text với trợ lý AI tiếng Trung, sửa lỗi ngữ pháp & gợi ý câu trả lời, chấm điểm cuối hội thoại.
- `TeacherTalkMainActivity` + `TeacherTalkNoteActivity` + `TTFeedbackActivity`: Audio giảng giải văn hóa & mẹo học của giáo viên bản xứ kèm ghi chú chi tiết.
- `SceneLessonActivity`: Bài học theo bối cảnh (nhà hàng, sân bay, mua sắm...).

---

### Phân hệ 9: Trung tâm Ôn tập & SRS (`review.*`) (27 màn)
| Nhóm | Màn hình gốc | Chức năng & UI |
| :--- | :--- | :--- |
| **Smart & AI Review** | `HC3StartReviewActivity`, `AIReviewChooseActivity`, `ReviewLoadingActivity`, `LessonReviewActivity`, `ReviewFinishActivity` | Ôn tập thông minh theo đường cong quên lãng (SRS), chọn kỹ năng cần ôn |
| **Chế độ Ôn chuyên biệt** | `FlashCardActivity`, `FlashCardWritingActivity`, `CharacterReviewActivity`, `CharacterWritingActivity`, `HC3TypingActivity`, `MatchingPairActivity`, `VideoReviewActivity`, `VideoActivity`, `HC3LiteralTransActivity` | Flashcard lật thẻ (4 mức nhớ), ôn viết chữ, ôn gõ chữ, nối cặp, ôn qua video bản xứ, dịch sát nghĩa |
| **Kho Kiến thức (KP Hub)** | `KpListEntranceActivity`, `KpWordList2Activity`, `KpGrammarList2Activity`, `KpCharList2Activity`, `HC3WordsListActivity`, `HC3GrammarListActivity`, `DifficultKpListActivity`, `ResourceSearchActivity` | Toàn bộ từ vựng / ngữ pháp / Hán tự đã học, mục **Từ hay sai (Difficult KP)**, thanh tìm kiếm toàn app |
| **Chi tiết Kiến thức** | `ResourceWordDetailActivity`, `HC3WordResourceDetailActivity`, `ResourceGrammarDetailActivity`, `ResourceCharDetailActivity`, `NewResourceCharDetailActivity` | Trang từ điển chi tiết: phát âm, ví dụ, video bản xứ, phân tích Hán tự, mức độ thành thạo SRS |

---

### Phân hệ 10: Mini-Games Arcade (`game.*`, `newgame.*`) (19 màn — 9 trò chơi)
Trích xuất đầy đủ từ `assets/game/cat1_main/game_information.json`:
1. `ListeningComprehensionGameActivity` (`l-1-comprehension` — Nghe hiểu)
2. `TranslationGameActivity` (`l-2-translation` — Nghe & Dịch nhanh)
3. `FluencyGameActivity` (`s-1-fluency` — Nói trôi chảy)
4. `VoiceRecallGameActivity` (`s-2-voicerecall` — Nhớ từ bằng giọng nói)
5. `ClassificationGameActivity` (`r-1-classification` — Phân loại từ vựng)
6. `MatchingGameActivity` (`r-2-matching` — Nối cặp siêu tốc)
7. `WordRecallGameActivity` (`w-1-wordrecall` — Nhớ & ghép chữ)
8. `GrammarGameActivity` (`w-2-grammar` — Ghép cấu trúc ngữ pháp)
9. `WordRecognitionGameActivity` (`c-1-wordrecognition` — Nhận diện Hán tự / Panda game)
- Kèm màn phụ trợ: `GameEntranceAcitity`, `GameIntroductionActivity`, `GamePathActivity`, `GameUnlockActivity`, `GameSuccessActivity`, `GameFailureActivity`, `GameEndActivity`.

---

### Phân hệ 11: Walkman — Nghe thụ động (`walkman.*`) (2 màn)
- `WalkManListActivity` + `WalkManActivity`: Danh sách bài nghe thụ động theo Unit, phát liên tục khi tắt màn hình (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`), tùy chỉnh lặp lại câu & khoảng nghỉ.

---

### Phân hệ 12: Gamification, Quests, Badges, Streak & Comments (13 màn)
- **Streak & Coin Shop (`streak.*`)**: `NewStreakActivity` (chuỗi ngày học + animation), `CoinShopActivity` (cửa hàng mua vật phẩm Streak Freeze / Revive bằng xu), `ReviveSuccActivity`.
- **Daily Quests (`mission.*`)**: `DailyQuestDisplayActivity` (3 nhiệm vụ mỗi ngày + thanh thưởng rương xu).
- **Badges (`badge.*`)**: `AllBadgesActivity`, `LevelBadgeDetailActivity`, `RecordBadgeDetailActivity`, `LegacyBadgeActivity`.
- **Comments (`ui.comment.*`)**: `CommentsActivity` (bình luận, like/dislike, báo cáo ngay dưới từng câu hỏi bài học).

---

### Phân hệ 13: VIP / Premium / Billing (`premium.*`) (5 màn)
- `PremiumIntroActivity`: Bảng so sánh quyền lợi Free vs Premium (`PremiumIntroTable`).
- `PremiumPlusIntroActivity`: Giới thiệu gói Premium+ (mở khóa Immerse + HSK Reading + AI).
- `PremiumPurchaseActivity2New`: Màn chọn gói 1 tháng / 3 tháng / 12 tháng + thanh toán Google Play Billing / VietQR.
- `SpecialSaleActivity`: Màn khuyến mãi đếm ngược (Flash Sale).
- `PurchaseSucceededActivity`: Màn chúc mừng kích hoạt VIP thành công.

---

### Phân hệ 14: Profile, Settings, Messages & FAQ (`profile.*`, `message.*`) (17 màn)
- **Hồ sơ**: `ProfileActivity`, `SetNameActivity`, `SetEmailActivity`, `SetPasswordActivity`, `PicSelectForAndroid15Activity`, `CorpForAndroid15Acvitiy`.
- **Cài đặt**: `SettingsActivity`, `DisplaySettingActivity` (Giản thể/Phồn thể, Pinyin, Dark Mode), `AudioSpeedSettingActivity`, `SelectLanguageActivity`, `SetRemainderActivity` (nhắc giờ học mỗi ngày).
- **Hỗ trợ & Tin nhắn**: `FAQCategoryActivity`, `FAQCategoryDetailActivity`, `FAQItemActivity`, `FeedBackActivity`, `MessageListActivity`, `MessageActivity`.

---

## 3. Lộ trình Dựng lại 6 Phase (Từ bản v1 hiện tại lên 100% Parity)

| Phase | Phạm vi dựng | Màn hình & Tính năng chốt hạ |
| :--- | :--- | :--- |
| **Phase 1: Core UI Parity & Onboarding** | Thay toàn bộ giao diện v1 bằng đúng Design System `#00D592` + Dark Mode + 3D Buttons + 4 Tab Home chuẩn | `Splash`, `PreLogin`, `Login/Register`, `AccountPathSelect`, `HomeActivity` (4 tab + Topbar Streak/Coin/Course), `HomeFragment` (cây lộ trình uốn lượn chuẩn), `DisplaySetting`, `Settings` |
| **Phase 2: Full Lesson Engine (Top 12 dạng câu hỏi + Audio)** | Nâng cấp `LessonPlayer` hỗ trợ âm thanh thật (TTS/MP3), Bottom Sheet kết quả đúng/sai, giải thích & bình luận | `Q201WordCard`, `Q202GrammarCard`, `Q6ImageSelect`, `Q8WordSelect`, `Q19Label` (ghép câu), `Q28ListeningSelect`, `Q46Matching`, `Q47Input`, `Q106Flip`, `WriteHanziFragment`, `GeneralEndingActivity`, `TipsAndNotes`, `Comments` |
| **Phase 3: Pinyin, Tone & Hanzi Writing Pro** | Dựng trọn bộ module nền tảng cho người mới | Bảng Pinyin tương tác (`PyMain`), luyện 4 thanh điệu (`ToneLesson`), bộ dữ liệu nét viết SVG từ **Make Me a Hanzi** + chấm nét viết đúng thứ tự (`CharLesson`, `CharWriting`, `FastWriting`) |
| **Phase 4: SRS Review Hub & Gamification** | Xây hệ thống giữ chân người học | `KpList` (Từ vựng / Ngữ pháp / Hán tự đã học + Tìm kiếm), `DifficultKp`, `FlashCard`, `MatchingPair`, `Calendar`, `NewStreak`, `CoinShop`, `DailyQuest`, `AllBadges` |
| **Phase 5: Immerse, HSK Reading & Walkman** | Nội dung đọc hiểu & nghe thụ động cao cấp | `ImmerseMainPage`, trình phát video/podcast đồng bộ phụ đề chạm-để-tra-từ, `HSKReading` phân cấp + quiz cuối bài + AI phân tích câu, `WalkMan` phát nền |
| **Phase 6: Speaking AI, Mini-Games & Billing** | Hoàn thiện tính năng ăn tiền & Premium+ | Chấm phát âm (`Q36Speaking` qua Azure Speech / Sherpa-ONNX), `AIChat` hội thoại nhập vai, 9 Mini-Games (`Matching`, `WordRecognition`, `Classification`, ...), 5 màn `Premium` + Google Play Billing / VietQR |

