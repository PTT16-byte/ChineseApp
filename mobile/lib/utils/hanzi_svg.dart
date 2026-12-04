import 'dart:ui';

/// Pure-Dart Make Me a Hanzi SVG path parser & stroke-order/direction evaluator.
/// Coordinate space of Make Me a Hanzi: 1024x1024 with Y flipped (`translate(0, 900) scale(1, -1)`).
class HanziSvgUtils {
  static Offset toCanvas(double x, double y, double size) {
    final scale = size / 1024.0;
    return Offset(x * scale, (900.0 - y) * scale);
  }

  /// Parses Make Me a Hanzi SVG stroke path (`M`, `L`, `Q`, `C`, `Z`).
  static Path parseStrokePath(String d, double size) {
    final path = Path();
    if (d.isEmpty) return path;

    final tokens = RegExp(r'[MLQCZmlqcz]|-?\d+(?:\.\d+)?')
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList();

    int i = 0;
    String cmd = '';

    double nextNum() => double.parse(tokens[i++]);
    bool hasMoreNums() => i < tokens.length && !RegExp(r'^[MLQCZmlqcz]$').hasMatch(tokens[i]);

    while (i < tokens.length) {
      final tok = tokens[i];
      if (RegExp(r'^[MLQCZmlqcz]$').hasMatch(tok)) {
        cmd = tok;
        i++;
      }

      if (cmd == 'Z' || cmd == 'z') {
        path.close();
        continue;
      }

      if (!hasMoreNums()) break;

      if (cmd == 'M') {
        final p = toCanvas(nextNum(), nextNum(), size);
        path.moveTo(p.dx, p.dy);
        cmd = 'L';
      } else if (cmd == 'L') {
        final p = toCanvas(nextNum(), nextNum(), size);
        path.lineTo(p.dx, p.dy);
      } else if (cmd == 'Q') {
        final c = toCanvas(nextNum(), nextNum(), size);
        final p = toCanvas(nextNum(), nextNum(), size);
        path.quadraticBezierTo(c.dx, c.dy, p.dx, p.dy);
      } else if (cmd == 'C') {
        final c1 = toCanvas(nextNum(), nextNum(), size);
        final c2 = toCanvas(nextNum(), nextNum(), size);
        final p = toCanvas(nextNum(), nextNum(), size);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p.dx, p.dy);
      } else {
        i++;
      }
    }
    return path;
  }

  /// Converts a raw Make Me a Hanzi median polyline `[[x, y], ...]` to canvas `Offset`s.
  static List<Offset> convertMedian(List<List<double>> raw, double size) {
    return raw.map((pt) => toCanvas(pt[0], pt[1], size)).toList();
  }

  /// Builds a Flutter `Path` from median points (for brush-sweep animation & direction guide).
  static Path buildMedianPath(List<Offset> pts) {
    final p = Path();
    if (pts.isEmpty) return p;
    p.moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    return p;
  }

  static double _polylineLength(List<Offset> pts) {
    double total = 0;
    for (int i = 1; i < pts.length; i++) {
      total += (pts[i] - pts[i - 1]).distance;
    }
    return total;
  }

  static List<Offset> _resample(List<Offset> pts, int count) {
    if (pts.length <= 1) return List.filled(count, pts.isEmpty ? Offset.zero : pts.first);
    final total = _polylineLength(pts);
    if (total < 1e-3) return List.filled(count, pts.first);

    final out = <Offset>[pts.first];
    final step = total / (count - 1);
    double accum = 0;
    int seg = 1;
    Offset prev = pts.first;

    while (out.length < count && seg < pts.length) {
      final curr = pts[seg];
      final d = (curr - prev).distance;
      if (accum + d >= step) {
        final t = (step - accum) / (d == 0 ? 1 : d);
        final nx = prev.dx + t * (curr.dx - prev.dx);
        final ny = prev.dy + t * (curr.dy - prev.dy);
        final np = Offset(nx, ny);
        out.add(np);
        prev = np;
        accum = 0;
      } else {
        accum += d;
        prev = curr;
        seg++;
      }
    }
    while (out.length < count) {
      out.add(pts.last);
    }
    return out;
  }

  /// Evaluates a user-drawn stroke against the expected Make Me a Hanzi median.
  /// Checks start position, end position, stroke direction (prevents backwards drawing),
  /// minimum length, and average deviation from the median path.
  static StrokeEvalResult scoreStroke(
    List<Offset> userPts,
    List<Offset> expectedMedian,
    double canvasSize,
  ) {
    if (expectedMedian.length < 2) {
      return const StrokeEvalResult(ok: true, accuracy: 100, feedback: 'Chuẩn xác!');
    }
    if (userPts.length < 2) {
      return const StrokeEvalResult(ok: false, accuracy: 0, feedback: 'Nét vẽ quá ngắn, hãy kéo theo mũi tên.');
    }

    final userLen = _polylineLength(userPts);
    final medLen = _polylineLength(expectedMedian);

    // Short dot stroke (点) needs gentler length/direction rules
    final isShortDot = medLen < canvasSize * 0.14;
    if (!isShortDot && userLen < medLen * 0.42) {
      return const StrokeEvalResult(ok: false, accuracy: 30, feedback: 'Nét hơi ngắn! Hãy kéo hết chiều dài nét.');
    }

    final startDist = (userPts.first - expectedMedian.first).distance / canvasSize;
    final endDist = (userPts.last - expectedMedian.last).distance / canvasSize;

    // Direction check via vector cosine similarity
    final uv = userPts.last - userPts.first;
    final mv = expectedMedian.last - expectedMedian.first;
    final uMag = uv.distance;
    final mMag = mv.distance;
    double cosSim = 1.0;
    if (!isShortDot && uMag > 4 && mMag > 4) {
      cosSim = (uv.dx * mv.dx + uv.dy * mv.dy) / (uMag * mMag);
      if (cosSim < 0.25) {
        return const StrokeEvalResult(
          ok: false,
          accuracy: 25,
          feedback: 'Sai hướng nét! Hãy vẽ đúng chiều mũi tên gợi ý.',
        );
      }
    }

    if (startDist > 0.26) {
      return const StrokeEvalResult(
        ok: false,
        accuracy: 40,
        feedback: 'Sai vị trí bắt đầu! Hãy đặt bút tại chấm tròn màu xanh.',
      );
    }

    if (endDist > 0.30) {
      return const StrokeEvalResult(
        ok: false,
        accuracy: 45,
        feedback: 'Chưa kéo đúng điểm kết thúc nét.',
      );
    }

    // Average point-to-point distance on resampled curves
    final uSample = _resample(userPts, 16);
    final mSample = _resample(expectedMedian, 16);
    double sumDist = 0;
    for (int i = 0; i < 16; i++) {
      sumDist += (uSample[i] - mSample[i]).distance / canvasSize;
    }
    final avgDev = sumDist / 16.0;

    if (avgDev > 0.22) {
      return const StrokeEvalResult(
        ok: false,
        accuracy: 50,
        feedback: 'Nét hơi lệch quỹ đạo. Hãy tô sát nét mẫu hơn nhé!',
      );
    }

    final score = (100 - (avgDev * 220)).round().clamp(70, 100);
    return StrokeEvalResult(
      ok: true,
      accuracy: score,
      feedback: score >= 90 ? 'Nét viết cực chuẩn! ($score%)' : 'Đúng thứ tự & hướng nét! ($score%)',
    );
  }
}

class StrokeEvalResult {
  final bool ok;
  final int accuracy;
  final String feedback;

  const StrokeEvalResult({
    required this.ok,
    required this.accuracy,
    required this.feedback,
  });
}
