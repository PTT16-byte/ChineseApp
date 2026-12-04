import json
import re
import unicodedata
from typing import Any
from urllib.parse import quote

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import User, VocabItem
from app.security import get_current_user

router = APIRouter(prefix="/v1", tags=["ai-speaking-games"])


# ---------------------------------------------------------------------------
# 1. AI CHAT SCENARIOS & ROLEPLAY TUTOR ENGINE
# ---------------------------------------------------------------------------

AI_SCENARIOS: list[dict[str, Any]] = [
    {
        "id": "sc_milk_tea",
        "title": "Gọi trà sữa ở Thượng Hải",
        "title_zh": "在上海点奶茶",
        "hsk_level": 1,
        "ai_role": "Nhân viên quán trà sữa",
        "goal_vi": "Gọi đồ uống, chọn mức đường/đá và hỏi giá tiền.",
        "emoji": "🧋",
        "turns": [
            {
                "ai_zh": "你好！欢迎光临，请问你想喝点什么？",
                "ai_pinyin": "Nǐ hǎo! Huānyíng guānglín, qǐngwèn nǐ xiǎng hē diǎn shénme?",
                "ai_vi": "Xin chào! Chào mừng quý khách, xin hỏi bạn muốn uống gì ạ?",
                "suggestions": [
                    {"zh": "我要一杯珍珠奶茶。", "pinyin": "Wǒ yào yì bēi zhēnzhū nǎichá.", "vi": "Tôi muốn một ly trà sữa trân châu."},
                    {"zh": "请问有什么推荐的？", "pinyin": "Qǐngwèn yǒu shénme tuījiàn de?", "vi": "Xin hỏi có món nào ngon gợi ý không?"},
                    {"zh": "我要一杯冰美式咖啡。", "pinyin": "Wǒ yào yì bēi bīng měishì kāfēi.", "vi": "Tôi muốn một ly cà phê Americano đá."},
                ],
            },
            {
                "ai_zh": "好的！请问要大杯还是中杯？甜度和冰块怎么选？",
                "ai_pinyin": "Hǎo de! Qǐngwèn yào dà bēi háishì zhōng bēi? Tiándù hé bīngkuài zěnme xuǎn?",
                "ai_vi": "Vâng ạ! Xin hỏi bạn lấy ly lớn hay ly vừa? Chọn độ ngọt và đá thế nào ạ?",
                "suggestions": [
                    {"zh": "中杯，半糖，少冰。", "pinyin": "Zhōng bēi, bàn táng, shǎo bīng.", "vi": "Ly vừa, nửa đường, ít đá."},
                    {"zh": "大杯，不要糖，去冰。", "pinyin": "Dà bēi, bú yào táng, qù bīng.", "vi": "Ly lớn, không đường, không đá."},
                    {"zh": "大杯，正常糖，正常冰。", "pinyin": "Dà bēi, zhèngcháng táng, zhèngcháng bīng.", "vi": "Ly lớn, đường bình thường, đá bình thường."},
                ],
            },
            {
                "ai_zh": "没问题，一共十八块钱。请问您用微信还是支付宝付款？",
                "ai_pinyin": "Méi wèntí, yígòng shíbā kuài qián. Qǐngwèn nín yòng Wēixìn háishì Zhīfùbǎo fùkuǎn?",
                "ai_vi": "Không vấn đề gì, tổng cộng 18 tệ ạ. Bạn thanh toán bằng WeChat hay Alipay?",
                "suggestions": [
                    {"zh": "我用微信支付，谢谢！", "pinyin": "Wǒ yòng Wēixìn zhīfù, xièxie!", "vi": "Tôi trả bằng WeChat Pay, cảm ơn!"},
                    {"zh": "我可以用支付宝吗？", "pinyin": "Wǒ kěyǐ yòng Zhīfùbǎo ma?", "vi": "Tôi có thể dùng Alipay không?"},
                    {"zh": "我付现金，给你二十块。", "pinyin": "Wǒ fù xiànjīn, gěi nǐ èrshí kuài.", "vi": "Tôi trả tiền mặt, gửi bạn 20 tệ."},
                ],
            },
            {
                "ai_zh": "收到了！这是您的小票，请稍等两分钟，马上做好。",
                "ai_pinyin": "Shōudào le! Zhè shì nín de xiǎopiào, qǐng shāoděng liǎng fēnzhōng, mǎshàng zuò hǎo.",
                "ai_vi": "Đã nhận tiền ạ! Đây là hóa đơn của bạn, vui lòng đợi 2 phút, làm xong ngay ạ.",
                "suggestions": [
                    {"zh": "好的，谢谢你，再见！", "pinyin": "Hǎo de, xièxie nǐ, zàijiàn!", "vi": "Vâng, cảm ơn bạn, tạm biệt!"},
                    {"zh": "麻烦帮我打包一下。", "pinyin": "Máfan bāng wǒ dǎbāo yíxià.", "vi": "Phiền gói mang đi giúp tôi nhé."},
                    {"zh": "谢谢，辛苦了！", "pinyin": "Xièxie, xīnkǔ le!", "vi": "Cảm ơn, vất vả rồi!"},
                ],
            },
        ],
    },
    {
        "id": "sc_restaurant",
        "title": "Gọi món tại nhà hàng Bắc Kinh",
        "title_zh": "在北京餐厅点菜",
        "hsk_level": 2,
        "ai_role": "Phục vụ nhà hàng",
        "goal_vi": "Hỏi bàn trống, gọi món đặc sản và thanh toán.",
        "emoji": "🍜",
        "turns": [
            {
                "ai_zh": "晚上好！请问几位用餐？",
                "ai_pinyin": "Wǎnshang hǎo! Qǐngwèn jǐ wèi yòngcān?",
                "ai_vi": "Chào buổi tối! Xin hỏi quý khách đi mấy người ạ?",
                "suggestions": [
                    {"zh": "两位，请给我靠窗的位子。", "pinyin": "Liǎng wèi, qǐng gěi wǒ kàochuāng de wèizi.", "vi": "Hai người, cho tôi bàn gần cửa sổ."},
                    {"zh": "只有我一个人。", "pinyin": "Zhǐyǒu wǒ yí ge rén.", "vi": "Chỉ có một mình tôi thôi."},
                    {"zh": "我们四个人，有空桌吗？", "pinyin": "Wǒmen sì ge rén, yǒu kōng zhuō ma?", "vi": "Chúng tôi 4 người, còn bàn trống không?"},
                ],
            },
            {
                "ai_zh": "请这边坐。这是菜单，请问您想点什么菜？",
                "ai_pinyin": "Qǐng zhèbiān zuò. Zhè shì càidān, qǐngwèn nín xiǎng diǎn shénme cài?",
                "ai_vi": "Mời ngồi bên này. Đây là thực đơn, quý khách muốn gọi món gì ạ?",
                "suggestions": [
                    {"zh": "我要一份北京烤鸭和两碗米饭。", "pinyin": "Wǒ yào yí fèn Běijīng kǎoyā hé liǎng wǎn mǐfàn.", "vi": "Tôi gọi một phần vịt quay Bắc Kinh và 2 bát cơm."},
                    {"zh": "你们这里什么菜最有名？", "pinyin": "Nǐmen zhèlǐ shénme cài zuì yǒumíng?", "vi": "Ở đây món nào nổi tiếng nhất?"},
                    {"zh": "我要一盘宫保鸡丁，不要太辣。", "pinyin": "Wǒ yào yì pán gōngbǎo jīdīng, bú yào tài là.", "vi": "Cho tôi một đĩa gà Cung Bảo, đừng cay quá."},
                ],
            },
            {
                "ai_zh": "好的，马上为您上菜。还需要喝点什么吗？",
                "ai_pinyin": "Hǎo de, mǎshàng wèi nín shàngcài. Hái xūyào hē diǎn shénme ma?",
                "ai_vi": "Vâng, sẽ lên món ngay ạ. Quý khách có cần gọi thêm đồ uống không?",
                "suggestions": [
                    {"zh": "来一壶热茶吧，谢谢。", "pinyin": "Lái yì hú rè chá ba, xièxie.", "vi": "Cho một ấm trà nóng nhé, cảm ơn."},
                    {"zh": "两杯冰水就可以了。", "pinyin": "Liǎng bēi bīng shuǐ jiù kěyǐ le.", "vi": "Hai ly nước đá là được rồi."},
                    {"zh": "不用了，谢谢。", "pinyin": "Búyòng le, xièxie.", "vi": "Không cần đâu, cảm ơn."},
                ],
            },
            {
                "ai_zh": "祝您用餐愉快！如果需要买单随时叫我。",
                "ai_pinyin": "Zhù nín yòngcān yúkuài! Rúguǒ xūyào mǎidān suíshí jiào wǒ.",
                "ai_vi": "Chúc quý khách ngon miệng! Cần tính tiền cứ gọi tôi bất cứ lúc nào ạ.",
                "suggestions": [
                    {"zh": "服务员，买单！一共多少钱？", "pinyin": "Fúwùyuán, mǎidān! Yígòng duōshao qián?", "vi": "Phục vụ ơi, tính tiền! Tổng cộng bao nhiêu?"},
                    {"zh": "菜非常好吃，谢谢你！", "pinyin": "Cài fēicháng hǎochī, xièxie nǐ!", "vi": "Món ăn rất ngon, cảm ơn bạn!"},
                ],
            },
        ],
    },
    {
        "id": "sc_new_friend",
        "title": "Làm quen bạn mới",
        "title_zh": "认识新朋友",
        "hsk_level": 1,
        "ai_role": "Bạn học tiếng Trung (Tiểu Minh)",
        "goal_vi": "Chào hỏi, giới thiệu tên, quốc tịch và sở thích.",
        "emoji": "👋",
        "turns": [
            {
                "ai_zh": "你好！我叫小明，很高兴认识你。你叫什么名字？",
                "ai_pinyin": "Nǐ hǎo! Wǒ jiào Xiǎomíng, hěn gāoxìng rènshi nǐ. Nǐ jiào shénme míngzi?",
                "ai_vi": "Xin chào! Mình tên Tiểu Minh, rất vui được quen bạn. Bạn tên là gì?",
                "suggestions": [
                    {"zh": "你好！我叫阿明，我来自越南。", "pinyin": "Nǐ hǎo! Wǒ jiào Ā Míng, wǒ láizì Yuènán.", "vi": "Chào bạn! Mình tên Minh, mình đến từ Việt Nam."},
                    {"zh": "很高兴认识你！我是越南人。", "pinyin": "Hěn gāoxìng rènshi nǐ! Wǒ shì Yuènán rén.", "vi": "Rất vui được quen bạn! Mình là người Việt Nam."},
                ],
            },
            {
                "ai_zh": "哇，越南很漂亮！你学中文多长时间了？",
                "ai_pinyin": "Wa, Yuènán hěn piàoliang! Nǐ xué Zhōngwén duō cháng shíjiān le?",
                "ai_vi": "Oa, Việt Nam đẹp lắm! Bạn học tiếng Trung được bao lâu rồi?",
                "suggestions": [
                    {"zh": "我学中文三个月了。", "pinyin": "Wǒ xué Zhōngwén sān ge yuè le.", "vi": "Mình học tiếng Trung được 3 tháng rồi."},
                    {"zh": "我刚刚开始学，还在努力练习。", "pinyin": "Wǒ gānggāng kāishǐ xué, hái zài nǔlì liànxí.", "vi": "Mình mới bắt đầu học, vẫn đang chăm chỉ luyện tập."},
                ],
            },
            {
                "ai_zh": "你的中文说得很好！你平时有什么爱好？",
                "ai_pinyin": "Nǐ de Zhōngwén shuō de hěn hǎo! Nǐ píngshí yǒu shénme àihào?",
                "ai_vi": "Tiếng Trung của bạn nói tốt quá! Bình thường bạn có sở thích gì?",
                "suggestions": [
                    {"zh": "我喜欢看电影和听音乐。", "pinyin": "Wǒ xǐhuan kàn diànyǐng hé tīng yīnyuè.", "vi": "Mình thích xem phim và nghe nhạc."},
                    {"zh": "我喜欢旅游和吃中国菜。", "pinyin": "Wǒ xǐhuan lǚyóu hé chī Zhōngguó cài.", "vi": "Mình thích du lịch và ăn món Trung Quốc."},
                ],
            },
            {
                "ai_zh": "太棒了！以后我们可以经常一起练习中文！",
                "ai_pinyin": "Tài bàng le! Yǐhòu wǒmen kěyǐ jīngcháng yìqǐ liànxí Zhōngwén!",
                "ai_vi": "Tuyệt vời! Sau này chúng ta có thể thường xuyên luyện tiếng Trung cùng nhau!",
                "suggestions": [
                    {"zh": "好的，没问题！加个微信吧。", "pinyin": "Hǎo de, méi wèntí! Jiā ge Wēixìn ba.", "vi": "Được, không vấn đề gì! Kết bạn WeChat nhé."},
                    {"zh": "太好了，谢谢你！", "pinyin": "Tài hǎo le, xièxie nǐ!", "vi": "Tuyệt quá, cảm ơn bạn!"},
                ],
            },
        ],
    },
    {
        "id": "sc_taxi",
        "title": "Đi taxi & Hỏi đường",
        "title_zh": "打车和问路",
        "hsk_level": 2,
        "ai_role": "Tài xế taxi",
        "goal_vi": "Nói điểm đến, hỏi thời gian di chuyển và trả tiền xe.",
        "emoji": "🚕",
        "turns": [
            {
                "ai_zh": "师傅你好！请问您要去哪里？",
                "ai_pinyin": "Shīfu nǐ hǎo! Qǐngwèn nín yào qù nǎlǐ?",
                "ai_vi": "Chào bạn! Xin hỏi bạn muốn đi đâu ạ?",
                "suggestions": [
                    {"zh": "你好，我要去机场。", "pinyin": "Nǐ hǎo, wǒ yào qù jīchǎng.", "vi": "Chào bác, tôi muốn đi sân bay."},
                    {"zh": "请带我去市中心的酒店。", "pinyin": "Qǐng dài wǒ qù shìzhōngxīn de jiǔdiàn.", "vi": "Làm ơn chở tôi tới khách sạn ở trung tâm."},
                ],
            },
            {
                "ai_zh": "好的，请系好安全带。大概需要三十分钟。",
                "ai_pinyin": "Hǎo de, qǐng jì hǎo ānquándài. Dàgài xūyào sānshí fēnzhōng.",
                "ai_vi": "Vâng, mời bạn thắt dây an toàn. Khoảng chừng mất 30 phút.",
                "suggestions": [
                    {"zh": "好的，前面堵车吗？", "pinyin": "Hǎo de, qiánmiàn dǔchē ma?", "vi": "Vâng, phía trước có tắc đường không?"},
                    {"zh": "请问到那里大概多少钱？", "pinyin": "Qǐngwèn dào nàlǐ dàgài duōshao qián?", "vi": "Xin hỏi tới đó khoảng bao nhiêu tiền?"},
                ],
            },
            {
                "ai_zh": "今天路很顺畅，大概五十块钱。到了，就在前面停可以吗？",
                "ai_pinyin": "Jīntiān lù hěn shùnchàng, dàgài wǔshí kuài qián. Dào le, jiù zài qiánmiàn tíng kěyǐ ma?",
                "ai_vi": "Hôm nay đường rất thông thoáng, khoảng 50 tệ. Tới rồi, dừng ngay phía trước được không?",
                "suggestions": [
                    {"zh": "可以，谢谢师傅，请给我发票。", "pinyin": "Kěyǐ, xièxie shīfu, qǐng gěi wǒ fāpiào.", "vi": "Được ạ, cảm ơn bác tài, cho tôi xin hóa đơn."},
                    {"zh": "好，就在这里停吧，谢谢！", "pinyin": "Hǎo, jiù zài zhèlǐ tíng ba, xièxie!", "vi": "Vâng, dừng ngay đây nhé, cảm ơn!"},
                ],
            },
        ],
    },
    {
        "id": "sc_shopping",
        "title": "Mua quần áo & Trả giá",
        "title_zh": "买衣服和砍价",
        "hsk_level": 3,
        "ai_role": "Chủ shop thời trang",
        "goal_vi": "Hỏi size, thử đồ và mặc cả giá hợp lý.",
        "emoji": "🛍️",
        "turns": [
            {
                "ai_zh": "欢迎光临！这件外套是今年的新款，您想试一下吗？",
                "ai_pinyin": "Huānyíng guānglín! Zhè jiàn wàitào shì jīnnián de xīnkuǎn, nín xiǎng shì yíxià ma?",
                "ai_vi": "Chào mừng quý khách! Chiếc áo khoác này là mẫu mới năm nay, bạn muốn thử không?",
                "suggestions": [
                    {"zh": "这件很好看，有中号的吗？", "pinyin": "Zhè jiàn hěn hǎokàn, yǒu zhōnghào de ma?", "vi": "Chiếc này đẹp quá, có size M không?"},
                    {"zh": "有别的颜色吗？我想看看黑色的。", "pinyin": "Yǒu biéde yánsè ma? Wǒ xiǎng kànkan hēisè de.", "vi": "Có màu khác không? Tôi muốn xem màu đen."},
                ],
            },
            {
                "ai_zh": "有的，试衣间在右边。您穿这件非常合身！",
                "ai_pinyin": "Yǒu de, shìyījiān zài yòubiān. Nín chuān zhè jiàn fēicháng héshēn!",
                "ai_vi": "Có ạ, phòng thử đồ ở bên phải. Bạn mặc chiếc này rất vừa vặn!",
                "suggestions": [
                    {"zh": "请问这件多少钱？能便宜一点吗？", "pinyin": "Qǐngwèn zhè jiàn duōshao qián? Néng piányi yìdiǎn ma?", "vi": "Xin hỏi chiếc này bao nhiêu tiền? Rẻ hơn chút được không?"},
                    {"zh": "质量不错，打折吗？", "pinyin": "Zhìliàng búcuò, dǎzhé ma?", "vi": "Chất lượng ổn đấy, có giảm giá không?"},
                ],
            },
            {
                "ai_zh": "原价三百块，看您这么喜欢，给你打八折，两百四十块怎么样？",
                "ai_pinyin": "Yuánjià sānbǎi kuài, kàn nín zhème xǐhuan, gěi nǐ dǎ bā zhé, liǎngbǎi sìshí kuài zěnmeyàng?",
                "ai_vi": "Giá gốc 300 tệ, thấy bạn thích quá nên giảm 20%, còn 240 tệ thế nào?",
                "suggestions": [
                    {"zh": "两百块吧，我现在就买！", "pinyin": "Liǎngbǎi kuài ba, wǒ xiànzài jiù mǎi!", "vi": "200 tệ nhé, tôi mua ngay luôn!"},
                    {"zh": "成交！请帮我包起来。", "pinyin": "Chéngjiāo! Qǐng bāng wǒ bāo qǐlái.", "vi": "Chốt đơn! Gói giúp tôi nhé."},
                ],
            },
        ],
    },
]


class AiChatRequest(BaseModel):
    scenario_id: str
    user_text: str
    turn_index: int = 0


class SpeakingEvalRequest(BaseModel):
    target_hanzi: str
    target_pinyin: str = ""
    spoken_text: str


class GameRewardRequest(BaseModel):
    game_type: str
    score: int
    hsk_level: int = 1


def _has_cjk(text: str) -> bool:
    return any("\u4e00" <= ch <= "\u9fff" for ch in text)


def _strip_accents(s: str) -> str:
    nfkd = unicodedata.normalize("NFKD", s.lower())
    return "".join(c for c in nfkd if not unicodedata.combining(c))


def _clean_hanzi(s: str) -> str:
    return "".join(ch for ch in s if "\u4e00" <= ch <= "\u9fff")


@router.get("/ai/status")
def ai_provider_status():
    configured = bool(settings.llm_api_key)
    return {
        "mode": "llm" if configured else "builtin",
        "configured": configured,
        "base_url": settings.llm_base_url,
        "model": settings.llm_model,
    }


def _call_external_llm(scenario: dict[str, Any], user_text: str, turn_index: int) -> dict[str, Any] | None:
    if not settings.llm_api_key:
        return None
    endpoint = f"{settings.llm_base_url}/chat/completions"
    system_prompt = (
        f"You are a friendly Mandarin Chinese tutor roleplaying as '{scenario['ai_role']}' "
        f"in the scenario '{scenario['title']}' ({scenario['title_zh']}, HSK {scenario['hsk_level']}). "
        "Reply naturally in Simplified Chinese suitable for the student's HSK level. "
        "Return STRICT JSON ONLY (no markdown fence) with keys: "
        '{"ai_zh": "...", "ai_pinyin": "...", "ai_vi": "...", "turn_score": 85, '
        '"feedback_vi": "short Vietnamese grammar/naturalness feedback", '
        '"suggestions": [{"zh": "...", "pinyin": "...", "vi": "..."}, {"zh": "...", "pinyin": "...", "vi": "..."}], '
        '"done": false}. '
        "Set done=true only if turn_index >= 5 and conversation naturally concludes."
    )
    payload = {
        "model": settings.llm_model,
        "temperature": 0.6,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": f"Turn {turn_index + 1}. Student says: {user_text}"},
        ],
    }
    try:
        with httpx.Client(timeout=settings.llm_timeout_seconds) as client:
            r = client.post(
                endpoint,
                headers={
                    "Authorization": f"Bearer {settings.llm_api_key}",
                    "Content-Type": "application/json",
                },
                json=payload,
            )
        if r.status_code != 200:
            return None
        content = r.json()["choices"][0]["message"]["content"].strip()
        if content.startswith("```"):
            content = re.sub(r"^```(?:json)?\s*|\s*```$", "", content, flags=re.DOTALL).strip()
        parsed = json.loads(content)
        ai_zh = str(parsed.get("ai_zh", "")).strip()
        if not ai_zh:
            return None
        return {
            "provider": "llm",
            "done": bool(parsed.get("done", False)),
            "turn_index": turn_index + 1,
            "turn_score": max(0, min(100, int(parsed.get("turn_score", 85)))),
            "feedback_vi": str(parsed.get("feedback_vi", "Tốt lắm! Tiếp tục phát huy nhé.")),
            "ai_zh": ai_zh,
            "ai_pinyin": str(parsed.get("ai_pinyin", "")),
            "ai_vi": str(parsed.get("ai_vi", "")),
            "audio_url": f"/v1/audio/tts?text={quote(ai_zh)}",
            "suggestions": parsed.get("suggestions", [])[:3],
        }
    except Exception:
        return None


@router.get("/ai/scenarios")
def list_ai_scenarios():
    return [
        {
            "id": sc["id"],
            "title": sc["title"],
            "title_zh": sc["title_zh"],
            "hsk_level": sc["hsk_level"],
            "ai_role": sc["ai_role"],
            "goal_vi": sc["goal_vi"],
            "emoji": sc["emoji"],
            "total_turns": len(sc["turns"]),
            "opening": sc["turns"][0],
        }
        for sc in AI_SCENARIOS
    ]


@router.post("/ai/chat")
def ai_chat_turn(req: AiChatRequest):
    scenario = next((s for s in AI_SCENARIOS if s["id"] == req.scenario_id), None)
    if not scenario:
        raise HTTPException(status_code=404, detail="Scenario not found")

    user_text = req.user_text.strip()
    if not user_text:
        raise HTTPException(status_code=400, detail="Empty message")

    # Use external OpenAI-compatible LLM when LLM_API_KEY is configured in .env
    llm_reply = _call_external_llm(scenario, user_text, req.turn_index)
    if llm_reply is not None:
        return llm_reply

    # Fallback: built-in Mandarin Roleplay Engine (works offline / without API key)
    has_zh = _has_cjk(user_text)
    if has_zh and len(_clean_hanzi(user_text)) >= 4:
        turn_score = 95
        feedback_vi = "Tuyệt vời! Câu tiếng Trung tự nhiên và đúng ngữ cảnh."
    elif has_zh:
        turn_score = 85
        feedback_vi = "Tốt lắm! Bạn có thể nói câu dài hơn một chút để thêm tự nhiên."
    else:
        turn_score = 72
        feedback_vi = "Hiểu ý rồi! Lần sau thử dùng chữ Hán hoặc chọn gợi ý phía dưới để luyện phản xạ nhé."

    turns = scenario["turns"]
    next_idx = req.turn_index + 1

    if next_idx < len(turns):
        nxt = turns[next_idx]
        return {
            "done": False,
            "turn_index": next_idx,
            "turn_score": turn_score,
            "feedback_vi": feedback_vi,
            "ai_zh": nxt["ai_zh"],
            "ai_pinyin": nxt["ai_pinyin"],
            "ai_vi": nxt["ai_vi"],
            "audio_url": f"/v1/audio/tts?text={quote(nxt['ai_zh'])}",
            "suggestions": nxt["suggestions"],
        }

    # Final wrap-up turn
    closing_zh = "太棒了！你完成了这次情景对话，中文说得越来越自然了！"
    return {
        "done": True,
        "turn_index": next_idx,
        "turn_score": turn_score,
        "feedback_vi": feedback_vi,
        "ai_zh": closing_zh,
        "ai_pinyin": "Tài bàng le! Nǐ wánchéng le zhè cì qíngjǐng duìhuà, Zhōngwén shuō de yuèláiyuè zìrán le!",
        "ai_vi": "Tuyệt vời! Bạn đã hoàn thành tình huống hội thoại này, tiếng Trung ngày càng tự nhiên rồi!",
        "audio_url": f"/v1/audio/tts?text={quote(closing_zh)}",
        "suggestions": [],
    }


# ---------------------------------------------------------------------------
# 2. SPEAKING DRILLS & PRONUNCIATION SCORING (Q36Speaking)
# ---------------------------------------------------------------------------

CURATED_SPEAKING_DRILLS = [
    {"hanzi": "你好，很高兴认识你。", "pinyin": "Nǐ hǎo, hěn gāoxìng rènshi nǐ.", "meaning_vi": "Xin chào, rất vui được làm quen với bạn.", "hsk_level": 1, "tips_vi": "Chú ý biến điệu: 你好 (nǐ hǎo -> ní hǎo)."},
    {"hanzi": "请问这个多少钱？", "pinyin": "Qǐngwèn zhège duōshao qián?", "meaning_vi": "Xin hỏi cái này bao nhiêu tiền?", "hsk_level": 1, "tips_vi": "Thanh nhẹ ở 'ge' và 'shao', nhấn rõ 'qián' (thanh 2)."},
    {"hanzi": "我想喝一杯冰奶茶。", "pinyin": "Wǒ xiǎng hē yì bēi bīng nǎichá.", "meaning_vi": "Tôi muốn uống một ly trà sữa đá.", "hsk_level": 1, "tips_vi": "Biến điệu '一': yì bēi (thanh 4 trước thanh 1)."},
    {"hanzi": "谢谢你的帮助！", "pinyin": "Xièxie nǐ de bāngzhù!", "meaning_vi": "Cảm ơn sự giúp đỡ của bạn!", "hsk_level": 1, "tips_vi": "Đọc dứt khoát thanh 4 ở 'xiè' và 'zhù'."},
    {"hanzi": "今天天气非常好。", "pinyin": "Jīntiān tiānqì fēicháng hǎo.", "meaning_vi": "Hôm nay thời tiết rất đẹp.", "hsk_level": 1, "tips_vi": "Giữ đều thanh 1 ở 'jīntiān tiān'."},
    {"hanzi": "我每天都练习说中文。", "pinyin": "Wǒ měitiān dōu liànxí shuō Zhōngwén.", "meaning_vi": "Mỗi ngày tôi đều luyện nói tiếng Trung.", "hsk_level": 2, "tips_vi": "Âm uốn lưỡi 'shuō' và 'Zhōng'."},
    {"hanzi": "请问去地铁站怎么走？", "pinyin": "Qǐngwèn qù dìtiězhàn zěnme zǒu?", "meaning_vi": "Xin hỏi đi tới ga tàu điện ngầm đi đường nào?", "hsk_level": 2, "tips_vi": "Thanh 4 liên tiếp ở 'qù dì' và 'zhàn'."},
    {"hanzi": "这道菜的味道非常地道。", "pinyin": "Zhè dào cài de wèidào fēicháng dìdào.", "meaning_vi": "Hương vị món ăn này rất chuẩn vị.", "hsk_level": 3, "tips_vi": "Chú ý nhịp ngắt sau 'de'."},
]


@router.get("/speaking/drills")
def get_speaking_drills(
    hsk_level: int = Query(default=1, ge=1, le=6),
    limit: int = Query(default=10, ge=3, le=30),
    db: Session = Depends(get_db),
):
    results: list[dict[str, Any]] = []
    for d in CURATED_SPEAKING_DRILLS:
        if d["hsk_level"] == hsk_level:
            results.append({
                **d,
                "audio_url": f"/v1/audio/tts?text={quote(d['hanzi'])}",
            })

    need = max(0, limit - len(results))
    if need > 0:
        rows = db.scalars(
            select(VocabItem)
            .where(VocabItem.hsk_level == hsk_level)
            .order_by(func.random())
            .limit(need)
        ).all()
        for v in rows:
            zh = v.example_zh if (v.example_zh and len(v.example_zh) <= 22) else v.hanzi
            vi = v.example_vi if (v.example_zh and len(v.example_zh) <= 22 and v.example_vi) else v.meaning_vi
            results.append({
                "hanzi": zh,
                "pinyin": v.pinyin,
                "meaning_vi": vi or v.meaning_en,
                "hsk_level": v.hsk_level,
                "tips_vi": f"Luyện phát âm chuẩn từ HSK {v.hsk_level}: {v.hanzi} ({v.pinyin}).",
                "audio_url": f"/v1/audio/tts?text={quote(zh)}",
            })
    return results


@router.post("/speaking/evaluate")
def evaluate_speaking(req: SpeakingEvalRequest):
    target_chars = list(_clean_hanzi(req.target_hanzi))
    spoken = req.spoken_text.strip()
    if not target_chars:
        raise HTTPException(status_code=400, detail="Invalid target_hanzi")

    spoken_zh = _clean_hanzi(spoken)
    char_results: list[dict[str, Any]] = []

    if spoken_zh:
        # Match character-by-character against recognized Chinese transcript
        matched = 0
        spoken_pool = list(spoken_zh)
        for ch in target_chars:
            if ch in spoken_pool:
                spoken_pool.remove(ch)
                char_results.append({"char": ch, "ok": True})
                matched += 1
            else:
                char_results.append({"char": ch, "ok": False})
        score = round((matched / len(target_chars)) * 100)
    else:
        # Fallback: compare normalized pinyin tokens if user typed pinyin
        norm_target = re.sub(r"[^a-z0-9]", "", _strip_accents(req.target_pinyin))
        norm_spoken = re.sub(r"[^a-z0-9]", "", _strip_accents(spoken))
        if norm_target and norm_spoken:
            common = sum(1 for a, b in zip(norm_target, norm_spoken) if a == b)
            ratio = min(1.0, common / max(len(norm_target), len(norm_spoken)))
            score = round(ratio * 100)
        else:
            score = 0
        ok_count = round((score / 100) * len(target_chars))
        for idx, ch in enumerate(target_chars):
            char_results.append({"char": ch, "ok": idx < ok_count})

    if score >= 85:
        fb = "Phát âm xuất sắc! Rất rõ ràng và chuẩn xác."
    elif score >= 60:
        fb = "Khá tốt! Hãy nghe lại và luyện thêm các chữ màu đỏ nhé."
    else:
        fb = "Chưa khớp nhiều. Bấm loa 0.7x để nghe chậm rồi đọc lại từng chữ nhé."

    return {
        "overall_score": score,
        "chars": char_results,
        "feedback_vi": fb,
    }


# ---------------------------------------------------------------------------
# 3. MINI-GAMES ARCADE POOL & REWARDS (4,997 HSK Vocab)
# ---------------------------------------------------------------------------

@router.get("/games/pool")
def get_game_vocab_pool(
    hsk_level: int = Query(default=1, ge=1, le=6),
    limit: int = Query(default=24, ge=6, le=60),
    db: Session = Depends(get_db),
):
    rows = db.scalars(
        select(VocabItem)
        .where(VocabItem.hsk_level == hsk_level)
        .order_by(func.random())
        .limit(limit)
    ).all()

    return [
        {
            "id": v.id,
            "hanzi": v.hanzi,
            "pinyin": v.pinyin,
            "meaning_vi": v.meaning_vi or v.meaning_en,
            "hsk_level": v.hsk_level,
            "audio_url": f"/v1/audio/tts?text={quote(v.hanzi)}",
        }
        for v in rows
    ]


@router.post("/games/reward")
def claim_game_reward(
    req: GameRewardRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    xp_gain = max(5, min(60, req.score // 10))
    coin_gain = max(2, min(25, req.score // 25))
    user.xp = (user.xp or 0) + xp_gain
    user.coins = (user.coins or 0) + coin_gain
    db.add(user)
    db.commit()
    db.refresh(user)
    return {
        "xp_gained": xp_gain,
        "coins_gained": coin_gain,
        "total_xp": user.xp,
        "total_coins": user.coins,
    }


# ---------------------------------------------------------------------------
# 4. AI SENTENCE GRAMMAR ANALYZER (AIDetailActivity)
# ---------------------------------------------------------------------------

class SentenceAnalyzeRequest(BaseModel):
    sentence_zh: str = Field(min_length=1, max_length=300)
    pinyin: str = ""
    meaning_vi: str = ""


_GRAMMAR_PATTERNS: list[tuple[str, str, str]] = [
    ("因为", "因为... (所以...)", "Cấu trúc chỉ nguyên nhân – kết quả: 'Bởi vì... (cho nên...)'."),
    ("虽然", "虽然... (但是...)", "Cấu trúc nhượng bộ: 'Tuy rằng... (nhưng mà...)'."),
    ("如果", "如果... (就...)", "Cấu trúc điều kiện: 'Nếu... (thì...)'."),
    ("把", "Câu chữ 把 (S + 把 + O + V)", "Nhấn mạnh tác động làm thay đổi vị trí/trạng thái của tân ngữ O."),
    ("被", "Câu bị động 被", "Diễn tả hành động bị động: 'Bị / Được...'."),
    ("在", "在 + Địa điểm / Động từ", "Chỉ vị trí ('ở tại...') hoặc hành động đang diễn ra ('đang...')."),
    ("了", "Trợ từ động thái / ngữ khí 了", "Biểu thị hành động đã hoàn thành hoặc sự thay đổi trạng thái."),
    ("过", "Trợ từ 过 (V + 过)", "Biểu thị trải nghiệm đã từng làm gì trong quá khứ."),
    ("的", "Trợ từ kết cấu 的", "Nối định ngữ với danh từ (sở hữu hoặc tính chất: 'của...')."),
    ("得", "Trợ từ bổ ngữ 得 (V + 得 + Adj)", "Đánh giá mức độ hoặc kết quả của hành động."),
    ("想", "Động từ năng nguyện 想", "Biểu thị mong muốn hoặc dự định làm gì ('muốn...')."),
    ("要", "Động từ 要", "Biểu thị ý muốn dứt khoát, cần thiết hoặc sắp xảy ra."),
    ("吗", "Trợ từ nghi vấn 吗", "Đặt cuối câu trần thuật để tạo câu hỏi Có/Không."),
    ("呢", "Trợ từ ngữ khí 呢", "Dùng để hỏi ngược lại ('...thì sao?') hoặc làm mềm giọng."),
    ("很", "Phó từ mức độ 很", "Nối chủ ngữ và tính từ ('rất...'), thường bắt buộc trong câu tính từ tiếng Trung."),
    ("不", "Phó từ phủ định 不", "Phủ định hành động ở hiện tại/tương lai hoặc thói quen."),
    ("没", "Phó từ phủ định 没 / 没有", "Phủ định hành động đã xảy ra trong quá khứ hoặc sở hữu ('không có')."),
]


@router.post("/ai/analyze-sentence")
def analyze_sentence(req: SentenceAnalyzeRequest, db: Session = Depends(get_db)):
    zh = req.sentence_zh.strip()

    # 1. Try external LLM if configured in .env
    if settings.llm_api_key:
        try:
            endpoint = f"{settings.llm_base_url}/chat/completions"
            prompt = (
                "Analyze this Mandarin Chinese sentence for a Vietnamese learner. "
                "Return STRICT JSON ONLY with keys: "
                '{"summary_vi": "short explanation of sentence structure", '
                '"grammar_points": [{"pattern": "...", "explanation_vi": "..."}], '
                '"breakdown": [{"word": "...", "pinyin": "...", "meaning_vi": "...", "hsk": 1}], '
                '"similar_example": {"zh": "...", "pinyin": "...", "vi": "..."}}.\n'
                f"Sentence: {zh}\nPinyin: {req.pinyin}\nVietnamese: {req.meaning_vi}"
            )
            with httpx.Client(timeout=settings.llm_timeout_seconds) as client:
                r = client.post(
                    endpoint,
                    headers={
                        "Authorization": f"Bearer {settings.llm_api_key}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": settings.llm_model,
                        "temperature": 0.4,
                        "messages": [{"role": "user", "content": prompt}],
                    },
                )
            if r.status_code == 200:
                content = r.json()["choices"][0]["message"]["content"].strip()
                if content.startswith("```"):
                    content = re.sub(r"^```(?:json)?\s*|\s*```$", "", content, flags=re.DOTALL).strip()
                parsed = json.loads(content)
                parsed["provider"] = "llm"
                return parsed
        except Exception:
            pass

    # 2. Built-in Grammar + 4,997 HSK Vocab Token Analyzer (works offline / without key)
    grammar_points = []
    for key, title, desc in _GRAMMAR_PATTERNS:
        if key in zh:
            grammar_points.append({"pattern": title, "explanation_vi": desc})
        if len(grammar_points) >= 4:
            break
    if not grammar_points:
        grammar_points.append({
            "pattern": "Trật tự câu cơ bản (Chủ ngữ + Động từ + Tân ngữ)",
            "explanation_vi": "Tiếng Trung dùng trật tự SVO tương tự tiếng Việt; trạng ngữ thời gian/địa điểm thường đặt trước động từ.",
        })

    # Match substrings against PostgreSQL HSK vocab table
    clean = _clean_hanzi(zh)
    candidates: set[str] = set()
    for i in range(len(clean)):
        for ln in (3, 2, 1):
            if i + ln <= len(clean):
                candidates.add(clean[i : i + ln])

    vocab_map: dict[str, VocabItem] = {}
    if candidates:
        rows = db.scalars(select(VocabItem).where(VocabItem.hanzi.in_(list(candidates)))).all()
        for v in rows:
            vocab_map[v.hanzi] = v

    # Greedy longest-match segmentation
    breakdown = []
    i = 0
    seen_words: set[str] = set()
    while i < len(clean):
        matched = None
        for ln in (3, 2, 1):
            seg = clean[i : i + ln]
            if seg in vocab_map:
                matched = vocab_map[seg]
                i += ln
                break
        if matched:
            if matched.hanzi not in seen_words:
                seen_words.add(matched.hanzi)
                breakdown.append({
                    "word": matched.hanzi,
                    "pinyin": matched.pinyin,
                    "meaning_vi": matched.meaning_vi or matched.meaning_en,
                    "hsk": matched.hsk_level,
                })
        else:
            i += 1

    return {
        "provider": "builtin",
        "summary_vi": (
            f'Câu "{zh}" gồm {len(clean)} chữ Hán, '
            f'nhận diện được {len(grammar_points)} điểm ngữ pháp và {len(breakdown)} từ vựng HSK.'
        ),
        "grammar_points": grammar_points,
        "breakdown": breakdown[:10],
        "similar_example": {
            "zh": zh,
            "pinyin": req.pinyin,
            "vi": req.meaning_vi,
        },
    }
