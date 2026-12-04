from sqlalchemy.orm import Session

from app.models import ImmerseDialog, ReadingStory

STORIES_SEED = [
    dict(
        id="story_hsk1_friend",
        hsk_level=1,
        category="Làm quen",
        title_zh="你好，新朋友！",
        title_vi="Xin chào, bạn mới!",
        word_count=48,
        sentences=[
            {
                "zh": "你好！我叫小明。",
                "pinyin": "Nǐ hǎo! Wǒ jiào Xiǎomíng.",
                "vi": "Xin chào! Mình tên là Tiểu Minh.",
                "words": [
                    {"zh": "你好", "py": "nǐ hǎo", "vi": "Xin chào"},
                    {"zh": "我", "py": "wǒ", "vi": "Tôi / Mình"},
                    {"zh": "叫", "py": "jiào", "vi": "Tên là"},
                    {"zh": "小明", "py": "Xiǎomíng", "vi": "Tiểu Minh"},
                ],
            },
            {
                "zh": "我是大学生，我每天学习汉语。",
                "pinyin": "Wǒ shì dàxuéshēng, wǒ měitiān xuéxí Hànyǔ.",
                "vi": "Mình là sinh viên đại học, mỗi ngày mình đều học tiếng Trung.",
                "words": [
                    {"zh": "是", "py": "shì", "vi": "Là"},
                    {"zh": "大学生", "py": "dàxuéshēng", "vi": "Sinh viên đại học"},
                    {"zh": "每天", "py": "měitiān", "vi": "Mỗi ngày"},
                    {"zh": "学习", "py": "xuéxí", "vi": "Học tập"},
                    {"zh": "汉语", "py": "Hànyǔ", "vi": "Tiếng Trung"},
                ],
            },
            {
                "zh": "今天很高兴认识你！",
                "pinyin": "Jīntiān hěn gāoxìng rènshi nǐ!",
                "vi": "Hôm nay rất vui được làm quen với bạn!",
                "words": [
                    {"zh": "今天", "py": "jīntiān", "vi": "Hôm nay"},
                    {"zh": "高兴", "py": "gāoxìng", "vi": "Vui vẻ"},
                    {"zh": "认识", "py": "rènshi", "vi": "Quen biết"},
                ],
            },
        ],
        quiz=[
            {
                "question_vi": "Tiểu Minh đang làm gì mỗi ngày?",
                "options": ["Học tiếng Trung", "Đi du lịch", "Nấu ăn", "Xem phim"],
                "answer_index": 0,
            },
        ],
    ),
    dict(
        id="story_hsk1_family",
        hsk_level=1,
        category="Gia đình",
        title_zh="我的一家",
        title_vi="Gia đình của tôi",
        word_count=56,
        sentences=[
            {
                "zh": "我家有四口人：爸爸、妈妈、姐姐和我。",
                "pinyin": "Wǒ jiā yǒu sì kǒu rén: bàba, māma, jiějie hé wǒ.",
                "vi": "Nhà tôi có 4 người: bố, mẹ, chị gái và tôi.",
                "words": [
                    {"zh": "家", "py": "jiā", "vi": "Nhà / Gia đình"},
                    {"zh": "四口人", "py": "sì kǒu rén", "vi": "Bốn nhân khẩu"},
                    {"zh": "爸爸", "py": "bàba", "vi": "Bố"},
                    {"zh": "妈妈", "py": "māma", "vi": "Mẹ"},
                    {"zh": "姐姐", "py": "jiějie", "vi": "Chị gái"},
                ],
            },
            {
                "zh": "爸爸是医生，妈妈是老师。",
                "pinyin": "Bàba shì yīshēng, māma shì lǎoshī.",
                "vi": "Bố là bác sĩ, mẹ là giáo viên.",
                "words": [
                    {"zh": "医生", "py": "yīshēng", "vi": "Bác sĩ"},
                    {"zh": "老师", "py": "lǎoshī", "vi": "Giáo viên"},
                ],
            },
            {
                "zh": "我们都很喜欢吃妈妈做的菜。",
                "pinyin": "Wǒmen dōu hěn xǐhuan chī māma zuò de cài.",
                "vi": "Cả nhà đều rất thích ăn món mẹ nấu.",
                "words": [
                    {"zh": "都", "py": "dōu", "vi": "Đều"},
                    {"zh": "喜欢", "py": "xǐhuan", "vi": "Thích"},
                    {"zh": "做", "py": "zuò", "vi": "Làm / Nấu"},
                    {"zh": "菜", "py": "cài", "vi": "Món ăn"},
                ],
            },
        ],
        quiz=[
            {
                "question_vi": "Mẹ của nhân vật chính làm nghề gì?",
                "options": ["Bác sĩ", "Giáo viên", "Kỹ sư", "Đầu bếp"],
                "answer_index": 1,
            },
        ],
    ),
    dict(
        id="story_hsk2_weekend",
        hsk_level=2,
        category="Cuối tuần",
        title_zh="周末去喝茶",
        title_vi="Cuối tuần đi uống trà",
        word_count=85,
        sentences=[
            {
                "zh": "这个周末天气非常好，不冷也不热。",
                "pinyin": "Zhège zhōumò tiānqì fēicháng hǎo, bù lěng yě bú rè.",
                "vi": "Cuối tuần này thời tiết cực kỳ đẹp, không lạnh cũng không nóng.",
                "words": [
                    {"zh": "周末", "py": "zhōumò", "vi": "Cuối tuần"},
                    {"zh": "天气", "py": "tiānqì", "vi": "Thời tiết"},
                    {"zh": "非常", "py": "fēicháng", "vi": "Vô cùng / Rất"},
                    {"zh": "冷", "py": "lěng", "vi": "Lạnh"},
                    {"zh": "热", "py": "rè", "vi": "Nóng"},
                ],
            },
            {
                "zh": "下午两点，我和好朋友去茶馆喝茶聊天。",
                "pinyin": "Xiàwǔ liǎng diǎn, wǒ hé hǎo péngyou qù cháguǎn hē chá liáotiān.",
                "vi": "2 giờ chiều, tôi cùng bạn thân ra quán trà uống trà trò chuyện.",
                "words": [
                    {"zh": "下午", "py": "xiàwǔ", "vi": "Buổi chiều"},
                    {"zh": "茶馆", "py": "cháguǎn", "vi": "Quán trà"},
                    {"zh": "喝茶", "py": "hē chá", "vi": "Uống trà"},
                    {"zh": "聊天", "py": "liáotiān", "vi": "Trò chuyện"},
                ],
            },
            {
                "zh": "我们还买了一些新鲜的苹果带回家。",
                "pinyin": "Wǒmen hái mǎi le yìxiē xīnxiān de píngguǒ dài huíjiā.",
                "vi": "Chúng tôi còn mua một ít táo tươi mang về nhà.",
                "words": [
                    {"zh": "新鲜", "py": "xīnxiān", "vi": "Tươi mới"},
                    {"zh": "苹果", "py": "píngguǒ", "vi": "Quả táo"},
                    {"zh": "回家", "py": "huíjiā", "vi": "Về nhà"},
                ],
            },
        ],
        quiz=[
            {
                "question_vi": "Họ đi quán trà lúc mấy giờ?",
                "options": ["9 giờ sáng", "2 giờ chiều", "7 giờ tối", "12 giờ trưa"],
                "answer_index": 1,
            },
        ],
    ),
    dict(
        id="story_hsk3_travel",
        hsk_level=3,
        category="Du lịch",
        title_zh="第一次去北京",
        title_vi="Lần đầu tiên đến Bắc Kinh",
        word_count=110,
        sentences=[
            {
                "zh": "去年秋天，我第一次坐飞机去北京旅游。",
                "pinyin": "Qùnián qiūtiān, wǒ dì-yī cì zuò fēijī qù Běijīng lǚyóu.",
                "vi": "Mùa thu năm ngoái, lần đầu tiên tôi đi máy bay đến Bắc Kinh du lịch.",
                "words": [
                    {"zh": "去年", "py": "qùnián", "vi": "Năm ngoái"},
                    {"zh": "秋天", "py": "qiūtiān", "vi": "Mùa thu"},
                    {"zh": "第一次", "py": "dì-yī cì", "vi": "Lần đầu tiên"},
                    {"zh": "旅游", "py": "lǚyóu", "vi": "Du lịch"},
                ],
            },
            {
                "zh": "北京有很多历史名胜，比如长城和故宫。",
                "pinyin": "Běijīng yǒu hěn duō lìshǐ míngshèng, bǐrú Chángchéng hé Gùgōng.",
                "vi": "Bắc Kinh có rất nhiều danh lam lịch sử, ví dụ như Vạn Lý Trường Thành và Cố Cung.",
                "words": [
                    {"zh": "历史", "py": "lìshǐ", "vi": "Lịch sử"},
                    {"zh": "比如", "py": "bǐrú", "vi": "Ví dụ như"},
                    {"zh": "长城", "py": "Chángchéng", "vi": "Vạn Lý Trường Thành"},
                    {"zh": "故宫", "py": "Gùgōng", "vi": "Cố Cung"},
                ],
            },
            {
                "zh": "我还品尝了正宗的北京烤鸭，味道太香了！",
                "pinyin": "Wǒ hái pǐncháng le zhèngzōng de Běijīng kǎoyā, wèidào tài xiāng le!",
                "vi": "Tôi còn thưởng thức vịt quay Bắc Kinh chính gốc, hương vị thơm quá trời!",
                "words": [
                    {"zh": "正宗", "py": "zhèngzōng", "vi": "Chính gốc"},
                    {"zh": "烤鸭", "py": "kǎoyā", "vi": "Vịt quay"},
                    {"zh": "味道", "py": "wèidào", "vi": "Hương vị"},
                ],
            },
        ],
        quiz=[
            {
                "question_vi": "Nhân vật chính đã đến Bắc Kinh bằng phương tiện gì?",
                "options": ["Tàu hỏa", "Máy bay", "Xe buýt", "Ô tô"],
                "answer_index": 1,
            },
        ],
    ),
    dict(
        id="story_hsk4_habit",
        hsk_level=4,
        category="Phát triển bản thân",
        title_zh="坚持的力量",
        title_vi="Sức mạnh của sự kiên trì",
        word_count=130,
        sentences=[
            {
                "zh": "学习一门外语并不容易，最重要的是每天坚持。",
                "pinyin": "Xuéxí yì mén wàiyǔ bìng bù róngyì, zuì zhòngyào de shì měitiān jiānchí.",
                "vi": "Học một ngoại ngữ không hề dễ, điều quan trọng nhất là kiên trì mỗi ngày.",
                "words": [
                    {"zh": "外语", "py": "wàiyǔ", "vi": "Ngoại ngữ"},
                    {"zh": "容易", "py": "róngyì", "vi": "Dễ dàng"},
                    {"zh": "重要", "py": "zhòngyào", "vi": "Quan trọng"},
                    {"zh": "坚持", "py": "jiānchí", "vi": "Kiên trì"},
                ],
            },
            {
                "zh": "即使每天只学十五分钟，一年以后也会有很大的进步。",
                "pinyin": "Jíshǐ měitiān zhǐ xué shíwǔ fēnzhōng, yì nián yǐhòu yě huì yǒu hěn dà de jìnbù.",
                "vi": "Cho dù mỗi ngày chỉ học 15 phút, sau một năm cũng sẽ có bước tiến rất lớn.",
                "words": [
                    {"zh": "即使", "py": "jíshǐ", "vi": "Cho dù"},
                    {"zh": "进步", "py": "jìnbù", "vi": "Tiến bộ"},
                ],
            },
        ],
        quiz=[
            {
                "question_vi": "Theo bài đọc, điều quan trọng nhất khi học ngoại ngữ là gì?",
                "options": ["Học 5 tiếng 1 tuần", "Kiên trì mỗi ngày", "Chỉ học ngữ pháp", "Đi nước ngoài"],
                "answer_index": 1,
            },
        ],
    ),
]

DIALOGS_SEED = [
    dict(
        id="dlg_hsk1_meet",
        hsk_level=1,
        category="Làm quen",
        title_zh="初次见面",
        title_vi="Gặp gỡ lần đầu",
        duration_sec=60,
        lines=[
            {"speaker": "A", "role": "Tiểu Lan", "zh": "你好！请问你叫什么名字？", "pinyin": "Nǐ hǎo! Qǐngwèn nǐ jiào shénme míngzi?", "vi": "Xin chào! Xin hỏi bạn tên là gì?"},
            {"speaker": "B", "role": "Bạn", "zh": "你好！我叫阿明，我是越南人。", "pinyin": "Nǐ hǎo! Wǒ jiào Āmíng, wǒ shì Yuènán rén.", "vi": "Chào bạn! Mình tên là Minh, mình là người Việt Nam."},
            {"speaker": "A", "role": "Tiểu Lan", "zh": "很高兴认识你！你的汉语说得很好。", "pinyin": "Hěn gāoxìng rènshi nǐ! Nǐ de Hànyǔ shuō de hěn hǎo.", "vi": "Rất vui được quen bạn! Bạn nói tiếng Trung tốt quá."},
            {"speaker": "B", "role": "Bạn", "zh": "谢谢！我还在学习呢。", "pinyin": "Xièxie! Wǒ hái zài xuéxí ne.", "vi": "Cảm ơn! Mình vẫn đang học thôi."},
        ],
    ),
    dict(
        id="dlg_hsk1_milktea",
        hsk_level=1,
        category="Ăn uống",
        title_zh="点奶茶",
        title_vi="Gọi trà sữa tại quán",
        duration_sec=75,
        lines=[
            {"speaker": "A", "role": "Nhân viên", "zh": "欢迎光临！请问您想喝点什么？", "pinyin": "Huānyíng guānglín! Qǐngwèn nín xiǎng hē diǎn shénme?", "vi": "Chào mừng quý khách! Xin hỏi bạn muốn uống gì ạ?"},
            {"speaker": "B", "role": "Bạn", "zh": "我要一杯珍珠奶茶，少糖、去冰。", "pinyin": "Wǒ yào yì bēi zhēnzhū nǎichá, shǎo táng, qù bīng.", "vi": "Cho mình một ly trà sữa trân châu, ít đường, không đá."},
            {"speaker": "A", "role": "Nhân viên", "zh": "好的，一共二十块钱。", "pinyin": "Hǎo de, yígòng èrshí kuài qián.", "vi": "Vâng ạ, tổng cộng 20 tệ."},
            {"speaker": "B", "role": "Bạn", "zh": "给你钱，谢谢！", "pinyin": "Gěi nǐ qián, xièxie!", "vi": "Gửi bạn tiền, cảm ơn nhé!"},
        ],
    ),
    dict(
        id="dlg_hsk2_directions",
        hsk_level=2,
        category="Đi lại",
        title_zh="问路去地铁站",
        title_vi="Hỏi đường ra ga tàu điện ngầm",
        duration_sec=90,
        lines=[
            {"speaker": "B", "role": "Bạn", "zh": "请问，地铁站在哪儿？", "pinyin": "Qǐngwèn, dìtiězhàn zài nǎr?", "vi": "Xin hỏi, ga tàu điện ngầm ở đâu vậy ạ?"},
            {"speaker": "A", "role": "Người đi đường", "zh": "一直往前走，在第二个路口向左拐。", "pinyin": "Yìzhí wǎng qián zǒu, zài dì-èr gè lùkǒu xiàng zuǒ guǎi.", "vi": "Cứ đi thẳng về phía trước, đến ngã tư thứ hai thì rẽ trái."},
            {"speaker": "B", "role": "Bạn", "zh": "走过去大概需要几分钟？", "pinyin": "Zǒu guòqù dàgài xūyào jǐ fēnzhōng?", "vi": "Đi bộ sang đó khoảng mấy phút ạ?"},
            {"speaker": "A", "role": "Người đi đường", "zh": "很近，大概五分钟就到了。", "pinyin": "Hěn jìn, dàgài wǔ fēnzhōng jiù dào le.", "vi": "Rất gần, khoảng 5 phút là tới."},
        ],
    ),
    dict(
        id="dlg_hsk3_shopping",
        hsk_level=3,
        category="Mua sắm",
        title_zh="买衣服讲价",
        title_vi="Mua quần áo & trả giá",
        duration_sec=100,
        lines=[
            {"speaker": "B", "role": "Bạn", "zh": "老板，这件外套可以试穿一下吗？", "pinyin": "Lǎobǎn, zhè jiàn wàitào kěyǐ shìchuān yíxià ma?", "vi": "Chủ quán ơi, chiếc áo khoác này có thể mặc thử chút không?"},
            {"speaker": "A", "role": "Chủ quán", "zh": "当然可以，试衣间在后面。", "pinyin": "Dāngrán kěyǐ, shìyījiān zài hòumiàn.", "vi": "Tất nhiên rồi, phòng thử đồ ở phía sau."},
            {"speaker": "B", "role": "Bạn", "zh": "很合身！这件多少钱？能便宜一点吗？", "pinyin": "Hěn héshēn! Zhè jiàn duōshao qián? Néng piányi yìdiǎn ma?", "vi": "Rất vừa vặn! Cái này bao nhiêu tiền? Bớt chút được không?"},
            {"speaker": "A", "role": "Chủ quán", "zh": "原价两百，算你一百八吧！", "pinyin": "Yuánjià liǎngbǎi, suàn nǐ yìbǎi bā ba!", "vi": "Giá gốc 200, tính bạn 180 tệ nhé!"},
        ],
    ),
]


def seed_phase5_content(db: Session) -> None:
    for s in STORIES_SEED:
        sid = s["id"]
        obj = db.get(ReadingStory, sid)
        if obj is None:
            db.add(ReadingStory(**s))
        else:
            for k, v in s.items():
                if k != "id":
                    setattr(obj, k, v)

    for d in DIALOGS_SEED:
        did = d["id"]
        obj = db.get(ImmerseDialog, did)
        if obj is None:
            db.add(ImmerseDialog(**d))
        else:
            for k, v in d.items():
                if k != "id":
                    setattr(obj, k, v)
    db.commit()
