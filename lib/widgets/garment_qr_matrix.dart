import 'package:flutter/material.dart';

/// Deterministic QR-style matrix widget seeded from a garment [tagId]
/// (e.g. "WI-9652-1/10"). Renders 3 finder patterns + deterministic data modules
/// with zero external package dependency.
class GarmentQrMatrix extends StatelessWidget {
  final String tagId;
  final double size;

  const GarmentQrMatrix({
    super.key,
    required this.tagId,
    this.size = 156,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: CustomPaint(
        painter: _QrMatrixPainter(tagId),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final String tagId;
  _QrMatrixPainter(this.tagId);

  @override
  void paint(Canvas canvas, Size size) {
    const int grid = 15;
    final double cell = size.width / grid;
    final paint = Paint()..color = const Color(0xFF0F172A);
    final radius = Radius.circular(cell * 0.18);

    // Deterministic hash seed from tagId
    int hash = 2166136261;
    for (final code in tagId.codeUnits) {
      hash ^= code;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }

    bool isFinder(int r, int c) {
      final topLeft = r < 4 && c < 4;
      final topRight = r < 4 && c >= grid - 4;
      final bottomLeft = r >= grid - 4 && c < 4;
      return topLeft || topRight || bottomLeft;
    }

    bool finderFilled(int r, int c) {
      final lr = r < 4 ? r : r - (grid - 4);
      final lc = c < 4 ? c : c - (grid - 4);
      if (lr == 0 || lr == 3 || lc == 0 || lc == 3) return true;
      return (lr == 1 || lr == 2) && (lc == 1 || lc == 2) && (lr == lc || lr + lc == 3);
    }

    for (int r = 0; r < grid; r++) {
      for (int c = 0; c < grid; c++) {
        bool filled;
        if (isFinder(r, c)) {
          filled = finderFilled(r, c);
        } else {
          final bitSeed = ((hash ^ (r * 31 + c * 17)) * 1103515245 + 12345) & 0x7FFFFFFF;
          filled = (bitSeed >> 16) % 2 == 0;
        }
        if (filled) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(c * cell + 0.8, r * cell + 0.8, cell - 1.6, cell - 1.6),
              radius,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.tagId != tagId;
}
