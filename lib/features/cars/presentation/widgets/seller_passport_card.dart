import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/launchers.dart';
import '../../../sales/domain/logic/passport_validation.dart' show formatDocNumber;
import '../../../sales/presentation/widgets/passport_photo.dart';
import '../../domain/entities/car.dart';

/// Mashinaning eski (rasmiy) egasi — kimdan olingan: ismi, telefoni, pasport raqami, JShShIR va rasmlari.
///
/// [onEditIds] va [onCapture] berilsa — raqamlarni tahrirlash va rasmni yuklash/almashtirish mumkin
/// (mashina sahifasi); berilmasa — faqat ko'rish (shartnoma sahifasi).
class SellerPassportCard extends StatelessWidget {
  const SellerPassportCard({super.key, required this.car, this.onEditIds, this.onCapture});

  final Car car;
  final VoidCallback? onEditIds;
  final void Function(bool back)? onCapture;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = car.sellerName.isEmpty ? 'Ismi kiritilmagan' : car.sellerName;
    final number = car.sellerPassportNumber.isEmpty ? 'Kiritilmagan' : formatDocNumber(car.sellerPassportNumber);
    final hasPhotos = car.sellerPassportPhoto.isNotEmpty || car.sellerPassportPhotoBack.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onEditIds,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.badge_outlined, size: 22, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
                      ),
                      if (car.sellerPhone.isNotEmpty)
                        Text(formatPhoneNumber(car.sellerPhone), style: TextStyle(fontSize: 13, color: c.muted)),
                      Text('ID: $number', style: TextStyle(fontSize: 13, color: c.muted)),
                      // JShShIR endi so'ralmaydi: faqat avval kiritilgan bo'lsa ko'rinadi (vebdagidek).
                      if (car.sellerPassportPinfl.isNotEmpty)
                        Text('JShShIR: ${car.sellerPassportPinfl}', style: TextStyle(fontSize: 13, color: c.muted)),
                    ],
                  ),
                ),
                if (car.sellerPhone.isNotEmpty)
                  IconButton(
                    tooltip: 'Qo‘ng‘iroq qilish',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.call_rounded, size: 20, color: c.accent),
                    onPressed: () => callPhone(context, car.sellerPhone),
                  ),
                if (onEditIds != null) Icon(Icons.edit_outlined, size: 18, color: c.icon),
              ],
            ),
          ),
        ),
        // Vebda kamera yo'q: rasm faqat bor bo'lsa ko'rsatiladi.
        if (!kIsWeb || hasPhotos) ...[
          const SizedBox(height: 8),
          PassportSidesRow(front: car.sellerPassportPhoto, back: car.sellerPassportPhotoBack, onCapture: kIsWeb ? null : onCapture),
        ],
      ],
    );
  }
}
