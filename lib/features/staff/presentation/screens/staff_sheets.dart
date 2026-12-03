import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../domain/entities/staff_member.dart';
import '../../domain/usecases/staff_usecases.dart';

/// Xodim formasi natijasi. Tahrirlashda telefon va PIN ishlatilmaydi.
typedef StaffInput = ({String name, String phone, String pin, String position});

/// Lavozim uchun tez tanlanadigan yozuvlar (faqat matn).
const staffPositions = ['Menejer', 'Sotuvchi', 'Kassir'];

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => child,
);

/// Yangi xodim ([member] null) yoki tahrirlash (ism va lavozim).
Future<StaffInput?> showStaffSheet(BuildContext context, {StaffMember? member}) => _sheet(context, _StaffSheet(member: member));

/// Yangi 4 xonali PIN.
Future<String?> showResetPinSheet(BuildContext context, StaffMember member) => _sheet(context, _PinSheet(member: member));

class _Frame extends StatelessWidget {
  const _Frame({required this.title, this.subtitle, required this.children});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, style: TextStyle(fontSize: 13.5, color: c.muted))],
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _StaffSheet extends StatefulWidget {
  const _StaffSheet({this.member});

  final StaffMember? member;

  @override
  State<_StaffSheet> createState() => _StaffSheetState();
}

class _StaffSheetState extends State<_StaffSheet> {
  late final _name = TextEditingController(text: widget.member?.name ?? '');
  late final _position = TextEditingController(text: widget.member?.position ?? '');
  final _phone = TextEditingController(text: '+998 ');
  final _pin = TextEditingController();
  String? _error;

  bool get _isNew => widget.member == null;

  @override
  void dispose() {
    for (final c in [_name, _position, _phone, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final error = validateStaffInput(name: _name.text, phone: _isNew ? _phone.text : null, pin: _isNew ? _pin.text : null);
    if (error != null) return setState(() => _error = error);
    Navigator.pop<StaffInput>(context, (name: _name.text.trim(), phone: _phone.text, pin: _pin.text, position: _position.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _Frame(
      title: _isNew ? 'Yangi xodim' : 'Xodimni tahrirlash',
      subtitle: _isNew ? 'Xodim shu telefon va PIN bilan ilovaga kiradi' : formatPhoneNumber(widget.member!.phone),
      children: [
        LabeledField(label: 'Ismi', required: true, controller: _name, hint: 'Masalan: Azizbek', capitalize: true, maxLength: 60),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Lavozimi',
          controller: _position,
          hint: 'Masalan: Menejer',
          capitalize: true,
          maxLength: 40,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in staffPositions)
              ChoiceChip(label: Text(p), selected: _position.text.trim() == p, onSelected: (_) => setState(() => _position.text = p)),
          ],
        ),
        if (_isNew) ...[
          const SizedBox(height: 14),
          LabeledField(
            label: 'Telefon raqami (login)',
            required: true,
            controller: _phone,
            phone: true,
            phoneKeepPrefix: true,
            hint: '+998 90 123 45 67',
          ),
          const SizedBox(height: 14),
          LabeledField(label: 'PIN (4 xonali)', required: true, controller: _pin, number: true, maxLength: 4, hint: '••••'),
        ],
        if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: TextStyle(fontSize: 13.5, color: c.badInk))],
        const SizedBox(height: 18),
        BigButton(label: _isNew ? 'Qo‘shish' : 'Saqlash', onPressed: _save),
      ],
    );
  }
}

class _PinSheet extends StatefulWidget {
  const _PinSheet({required this.member});

  final StaffMember member;

  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _save() {
    final error = validateStaffInput(name: widget.member.name, pin: _pin.text);
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, _pin.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _Frame(
      title: 'PIN tiklash',
      subtitle: '${widget.member.name}: yangi PIN bilan kiradi, eski sessiyalari yopiladi',
      children: [
        LabeledField(
          label: 'Yangi PIN (4 xonali)',
          required: true,
          controller: _pin,
          number: true,
          maxLength: 4,
          autofocus: true,
          hint: '••••',
        ),
        if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: TextStyle(fontSize: 13.5, color: c.badInk))],
        const SizedBox(height: 18),
        BigButton(label: 'Saqlash', onPressed: _save),
      ],
    );
  }
}
