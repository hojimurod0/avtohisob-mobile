part of 'notifications_screen.dart';

/// Bugungi holat: kechikkanlar, bugun va ertaga to'laydiganlar (telefondagi ma'lumotdan).
/// Faqatgina SalesBloc o'zgarganda qayta chiziladi (bildirishnoma ro'yxati scroll qilinganda emas).
class _TodayDigest extends StatelessWidget {
  const _TodayDigest({required this.onOpenDebtors});

  final VoidCallback onOpenDebtors;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return BlocBuilder<SalesBloc, SalesState>(
      buildWhen: (prev, curr) => prev.sales != curr.sales || prev.summaries != curr.summaries || prev.asOf != curr.asOf,
      builder: (context, s) {
        final overdue = s.overdue;
        final dueToday = s.dueToday;
        final todaySales = dueToday.where((x) => !s.summaryOf(x).isOverdue).toList();
        final tomorrow = s.dueInOneDay;

        String names(List<Sale> list) {
          final shown = list.take(3).map((x) => x.buyerName.split(' ').first).join(', ');
          return list.length > 3 ? '$shown va yana ${list.length - 3} kishi' : shown;
        }

        var todaySum = 0;
        for (final x in todaySales) {
          todaySum += s.summaryOf(x).next?.left ?? 0;
        }

        var tomorrowSum = 0;
        for (final x in tomorrow) {
          tomorrowSum += s.summaryOf(x).next?.left ?? 0;
        }

        final rows = [
          if (overdue.isNotEmpty)
            (
              Icons.warning_amber_rounded,
              c.bad,
              '${overdue.length} kishining to‘lovi kechikyapti',
              '${formatSom(s.overdueTotal)} · ${names(overdue)}',
            ),
          if (todaySales.isNotEmpty)
            (
              Icons.today_rounded,
              c.warn,
              'Bugun ${todaySales.length} kishi to‘lashi kerak',
              '${formatSom(todaySum)} · ${names(todaySales)}',
            ),
          if (tomorrow.isNotEmpty)
            (Icons.event_rounded, c.accent, 'Ertaga ${tomorrow.length} kishi to‘laydi', '${formatSom(tomorrowSum)} · ${names(tomorrow)}'),
        ];

        if (rows.isEmpty) {
          return Panel(
            color: c.okBg,
            border: false,
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: c.okInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bugun kechikkan va to‘lov kuni kelgan mijoz yo‘q',
                    style: TextStyle(fontWeight: FontWeight.w600, color: c.okInk),
                  ),
                ),
              ],
            ),
          );
        }

        return Panel(
          onTap: onOpenDebtors,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Bugungi holat',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
                  ),
                  const Spacer(),
                  Text(
                    'Qarzdorlar',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.accent),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 18, color: c.accent),
                ],
              ),
              for (final r in rows) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: r.$2.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                      child: Icon(r.$1, size: 20, color: r.$2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.$3, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            r.$4,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Kun guruhi sarlavhasi va soni.
class _DayHeaderView extends StatelessWidget {
  const _DayHeaderView({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted, letterSpacing: -0.2),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(color: c.line.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(10)),
            child: Text(
              '$count',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Qidiruv maydoni.
class _NotificationSearchBar extends StatelessWidget {
  const _NotificationSearchBar({required this.controller, required this.onChanged, required this.onClear});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line),
      ),
      child: TextField(
        controller: controller,
        autofocus: true,
        style: TextStyle(fontSize: 14, color: c.ink),
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'Xabar yoki mijoz bo‘yicha qidirish...',
          hintStyle: TextStyle(fontSize: 13.5, color: c.muted),
          prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.muted),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(icon: const Icon(Icons.clear_rounded, size: 18), color: c.muted, onPressed: onClear)
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }
}

/// Toifalar filtri qatori.
class _FilterChipsRow extends StatelessWidget {
  const _FilterChipsRow({required this.state, required this.onSelect});

  final NotificationsState state;
  final ValueChanged<NotificationFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    final active = state.unreadOnly ? NotificationFilter.unread : state.filter;
    final overdueCount = state.overdueCount;
    final paymentCount = state.paymentCount;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _FilterChipButton(
            label: 'Hammasi',
            count: state.items.length,
            selected: active == NotificationFilter.all,
            onTap: () => onSelect(NotificationFilter.all),
          ),
          const SizedBox(width: 8),
          _FilterChipButton(
            label: 'O‘qilmagan',
            count: state.unread,
            selected: active == NotificationFilter.unread,
            highlightCount: state.unread > 0,
            onTap: () => onSelect(NotificationFilter.unread),
          ),
          if (overdueCount > 0) ...[
            const SizedBox(width: 8),
            _FilterChipButton(
              label: 'Kechikkanlar',
              count: overdueCount,
              selected: active == NotificationFilter.overdue,
              onTap: () => onSelect(NotificationFilter.overdue),
            ),
          ],
          if (paymentCount > 0) ...[
            const SizedBox(width: 8),
            _FilterChipButton(
              label: 'To‘lovlar',
              count: paymentCount,
              selected: active == NotificationFilter.payment,
              onTap: () => onSelect(NotificationFilter.payment),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({required this.label, required this.selected, required this.onTap, this.count, this.highlightCount = false});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool highlightCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accent.withValues(alpha: 0.12) : c.card,
      shape: StadiumBorder(side: BorderSide(color: selected ? c.accent : c.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? c.accent : c.ink,
                ),
              ),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? c.accent : (highlightCount ? c.badge.withValues(alpha: 0.14) : c.line.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? c.onAccent : (highlightCount ? c.badge : c.muted),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// O'qilgan deb belgilash uchun chapga/o'ngga siljitish (Swipe action).
class _NotificationDismissible extends StatelessWidget {
  const _NotificationDismissible({required this.item, required this.onMarkRead, required this.child});

  final AppNotification item;
  final VoidCallback onMarkRead;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (item.isRead) return child;
    final c = context.colors;
    return Dismissible(
      key: Key('dismiss_${item.id}'),
      direction: DismissDirection.horizontal,
      confirmDismiss: (direction) async {
        HapticFeedback.lightImpact();
        onMarkRead();
        return false;
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(color: c.ok.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(Icons.done_all_rounded, color: c.ok),
            const SizedBox(width: 8),
            Text(
              'O‘qildi',
              style: TextStyle(color: c.ok, fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: c.ok.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'O‘qildi',
              style: TextStyle(color: c.ok, fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(width: 8),
            Icon(Icons.done_all_rounded, color: c.ok),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Bitta bildirishnoma kartasi.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = switch (_kindOf(item.type)) {
      _Kind.overdue => (Icons.warning_amber_rounded, c.bad),
      _Kind.due => (Icons.today_rounded, c.warn),
      _Kind.payment => (Icons.payments_outlined, c.ok),
      _Kind.voided => (Icons.undo_rounded, c.bad),
      _Kind.sale => (Icons.sell_outlined, c.accent),
      _Kind.closed => (Icons.task_alt_rounded, c.ok),
      _Kind.other => (Icons.notifications_rounded, c.accent),
    };

    final timeStr = _whenLabel(item.createdAt);

    return Panel(
      onTap: onTap,
      radius: 14,
      padding: const EdgeInsets.all(14),
      color: item.isRead ? null : c.accent.withValues(alpha: 0.05),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: color),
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
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800, color: c.ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (timeStr.isNotEmpty)
                      Text(
                        timeStr,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.muted),
                      ),
                    if (!item.isRead) ...[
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
                if (item.body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.body,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
                  ),
                ],
                if (_kindOf(item.type) == _Kind.payment) _PartialBadge(notification: item),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ro'yxat oxiri: keyingi sahifa yuklanayotganda — kichik aylana; yuklanmasa — "Yana yuklash".
class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({required this.loading, required this.failed, required this.onRetry});

  final bool loading;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Center(
        child: loading
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : TextButton.icon(
                onPressed: onRetry,
                style: TextButton.styleFrom(foregroundColor: c.accent),
                icon: Icon(failed ? Icons.refresh_rounded : Icons.expand_more_rounded, size: 20),
                label: Text(failed ? 'Yuklanmadi — qayta urinish' : 'Yana yuklash', style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
      ),
    );
  }
}
