import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';

/// Yuqoridagi hisob kartasi: foydalanuvchining telefon raqami.
class AccountPhoneCard extends StatefulWidget {
  const AccountPhoneCard({super.key});

  @override
  State<AccountPhoneCard> createState() => _AccountPhoneCardState();
}

class _AccountPhoneCardState extends State<AccountPhoneCard> {
  late final Future<String?> _phone = context.read<AuthBloc>().loadSavedPhone();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.accent,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Icon(Icons.person_rounded, color: c.onAccent, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Foydalanuvchi hisobi',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.heroMuted, letterSpacing: 0.2),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: c.okBg.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        'FAOL',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: c.heroUp),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FutureBuilder<String?>(
                  future: _phone,
                  builder: (_, snap) {
                    final raw = snap.data ?? '';
                    final formatted = raw.isEmpty ? 'AvtoHisob hisobi' : formatPhoneNumber(raw);
                    return Text(
                      formatted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.onHero, letterSpacing: 0.3),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
