part of 'notifications_screen.dart';

/// Dastlabki yuklanishda ko'rinadigan chiroyli animatsiyali skelet.
class _NotificationSkeletonList extends StatefulWidget {
  const _NotificationSkeletonList();

  @override
  State<_NotificationSkeletonList> createState() => _NotificationSkeletonListState();
}

class _NotificationSkeletonListState extends State<_NotificationSkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.35, end: 0.75).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) => Column(
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Opacity(
                opacity: _anim.value,
                child: Panel(
                  radius: 14,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(12)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 140,
                              height: 14,
                              decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(6)),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              height: 11,
                              decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(5)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// To'lov oylik summadan kam bo'lsa: oy yopilmaguncha shu oy qisman to'langan deb turadi.
/// Belgi shu shartnomaning eng oxirgi to'lov xabarida, oy hali yopilmagan bo'lsa chiqadi.
class _PartialBadge extends StatelessWidget {
  const _PartialBadge({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final saleId = notification.saleId;
    if (saleId == null) return const SizedBox.shrink();
    final left = context.select<SalesBloc, int>((b) {
      final sale = b.state.saleById(saleId);
      if (sale == null || !sale.isPlan) return 0;
      final next = b.state.summaryOf(sale).next;
      return next != null && next.covered > 0 ? next.left : 0;
    });
    if (left <= 0) return const SizedBox.shrink();
    final isLatest = context.select<NotificationsCubit, bool>((cubit) {
      final mine = notification.createdAt;
      if (mine == null) return false;
      return !cubit.state.items.any(
        (x) => x.saleId == saleId && _kindOf(x.type) == _Kind.payment && x.createdAt != null && x.createdAt!.isAfter(mine),
      );
    });
    if (!isLatest) return const SizedBox.shrink();

    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: c.warnBg, borderRadius: BorderRadius.circular(8)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timelapse_rounded, size: 14, color: c.warnInk),
            const SizedBox(width: 4),
            Text(
              'Qisman to‘landi · ${formatMoney(left)} qoldi',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.warnInk),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bir mijozning bir kundagi bir nechta to'lovi — bitta karta.
class _PaymentGroupTile extends StatelessWidget {
  const _PaymentGroupTile({required this.group, required this.onTap});

  final NotificationGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final saleId = group.saleId;
    final buyer = saleId == null ? null : context.select<SalesBloc, String?>((b) => b.state.saleById(saleId)?.buyerName);
    final latest = group.latest;
    final timeStr = _whenLabel(latest.createdAt);
    final unread = group.hasUnread;

    return Panel(
      onTap: onTap,
      radius: 14,
      padding: const EdgeInsets.all(14),
      color: unread ? c.accent.withValues(alpha: 0.05) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.ok.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.payments_outlined, size: 22, color: c.ok),
              ),
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: c.ok, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${group.count}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${buyer ?? 'Mijoz'}: ${group.count} ta to‘lov',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: unread ? FontWeight.w800 : FontWeight.w600, color: c.ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (timeStr.isNotEmpty)
                      Text(
                        timeStr,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.muted),
                      ),
                    if (unread) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  group.total != null ? 'Jami ${formatMoney(group.total!)} to‘landi' : (latest.body.isEmpty ? latest.title : latest.body),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
                ),
                _PartialBadge(notification: latest),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'Ketma-ketligini ko‘rish',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.accent),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: c.accent),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// To'lovlar ketma-ketligi (eskisidan yangisiga) va pastda "Mijoz kartasi" tugmasi.
/// Tugma bosilsa `true` qaytadi — mijoz sahifasini chaqiruvchi ochadi.
class _PaymentSequenceSheet extends StatelessWidget {
  const _PaymentSequenceSheet({required this.group, this.buyerName});

  final NotificationGroup group;
  final String? buyerName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = group.lines;
    final day = group.latest.createdAt?.toLocal();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(buyerName ?? 'To‘lovlar', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(
                    '${list.length} ta to‘lov${day == null ? '' : ' · ${formatDate(DateTime(day.year, day.month, day.day))}'}',
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final n = list[i];
                final t = n.time?.toLocal();
                final time = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                final last = i == list.length - 1;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Vaqt chizig'i: raqamli doira va keyingisiga ulovchi chiziq.
                      SizedBox(
                        width: 34,
                        child: Column(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: c.ok, shape: BoxShape.circle),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                            if (!last) Expanded(child: Container(width: 2, color: c.ok.withValues(alpha: 0.3))),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: last ? 0 : 14),
                          child: Panel(
                            radius: 12,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(n.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                    ),
                                    if (n.amount != null) ...[
                                      Text(
                                        formatMoney(n.amount!),
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.ok),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    if (time.isNotEmpty)
                                      Text(
                                        time,
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted),
                                      ),
                                  ],
                                ),
                                if (n.subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(n.subtitle, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: BigButton(
                label: 'Mijoz kartasi',
                icon: Icons.person_rounded,
                onPressed: group.saleId == null ? null : () => Navigator.pop(context, true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
