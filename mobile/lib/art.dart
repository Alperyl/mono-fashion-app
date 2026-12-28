import 'package:material_ui/material_ui.dart';
import 'kolekt_theme.dart';
import 'catalog.dart';

// Normalized silhouettes keep the bundled catalogue usable without a network.
class Garment extends CustomPainter {
  final RowData item;
  Garment(this.item);
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 100;
    canvas.translate(
      (size.width - 100 * scale) / 2,
      (size.height - 100 * scale) / 2,
    );
    canvas.scale(scale);
    final cut = item['cut_type'];
    final bottom = item['department'] == 'Alt Giyim';
    final jacket = item['department'] == 'Dış Giyim';
    final hat = item['department'] == 'Aksesuar';
    final shape = Path();
    final seam = Path();
    if (bottom) {
      final double inset =
          const <String, double>{
            'Straight': 23,
            'Bootcut': 18,
            'Flared': 13,
            'Balloon': 26,
            'Baggy': 17,
            'Super Baggy': 11,
          }[cut] ??
          20;
      shape.moveTo(26, 9);
      shape.lineTo(74, 9);
      shape.quadraticBezierTo(cut == 'Balloon' ? 94 : 77, 48, 100 - inset, 90);
      shape.lineTo(54, 90);
      shape.lineTo(50, 38);
      shape.lineTo(46, 90);
      shape.lineTo(inset, 90);
      shape.quadraticBezierTo(cut == 'Balloon' ? 6 : 23, 48, 26, 9);
      seam.moveTo(26, 15);
      seam.lineTo(74, 15);
      seam.moveTo(50, 15);
      seam.lineTo(50, 35);
      seam.moveTo(26, 30);
      seam.lineTo(38, 15);
      seam.moveTo(62, 15);
      seam.lineTo(74, 30);
    } else if (hat) {
      shape.addRRect(
        RRect.fromLTRBR(20, 20, 80, 78, const Radius.circular(30)),
      );
      shape.addRRect(RRect.fromLTRBR(17, 60, 83, 80, const Radius.circular(6)));
      shape.fillType = PathFillType.nonZero;
      seam.moveTo(20, 60);
      seam.lineTo(80, 60);
    } else {
      final short = cut == 'Cropped Boxy';
      final double cuff = short ? 45 : 78;
      final double hem = short ? 74 : 86;
      shape.moveTo(38, 15);
      shape.quadraticBezierTo(50, 31, 62, 15);
      shape.lineTo(82, 23);
      shape.lineTo(96, cuff - 6);
      shape.lineTo(81, cuff);
      shape.lineTo(76, 42);
      shape.lineTo(77, hem);
      shape.lineTo(23, hem);
      shape.lineTo(24, 42);
      shape.lineTo(19, cuff);
      shape.lineTo(4, cuff - 6);
      shape.lineTo(18, 23);
      seam.moveTo(23, hem - 5);
      seam.lineTo(77, hem - 5);
      seam.moveTo(35, 16);
      seam.quadraticBezierTo(50, 39, 65, 16);
      if (!short) {
        seam.moveTo(50, 23);
        seam.lineTo(50, jacket ? hem : 45);
      }
    }
    shape.close();
    final color = Color(colors[item['color']] ?? 0xff777777);
    canvas.drawShadow(shape, GarmentPaint.shadow, 4, false);
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(color, GarmentPaint.highlight, .18)!,
            color,
            Color.lerp(color, GarmentPaint.shade, .2)!,
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );
    canvas.drawPath(
      seam,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = (color.computeLuminance() > .5
            ? GarmentPaint.darkSeam
            : GarmentPaint.lightSeam),
    );
  }

  @override
  bool shouldRepaint(Garment oldDelegate) => oldDelegate.item != item;
}
