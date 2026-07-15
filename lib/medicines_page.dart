import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with the other health pages.
// ---------------------------------------------------------------------------
const Color _pageBg = Color(0xFFF4F5FB);
const Color _cardWhite = Color(0xFFFFFFFF);
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _indigoSoft = Color(0xFFE8ECFE);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);

/// A single medicine reminder. Stored as JSON in SharedPreferences so the
/// list survives app restarts. No phone alarm is scheduled — this is an
/// in-app reminder list only.
class Medicine {
  final String name;
  final String quantity;
  final int hour; // 0..23
  final int minute; // 0..59

  Medicine({
    required this.name,
    required this.quantity,
    required this.hour,
    required this.minute,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'hour': hour,
    'minute': minute,
  };

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
    name: json['name'] as String,
    quantity: json['quantity'] as String,
    hour: json['hour'] as int,
    minute: json['minute'] as int,
  );

  TimeOfDay get time => TimeOfDay(hour: hour, minute: minute);
}

class MedicinesPage extends StatefulWidget {
  const MedicinesPage({super.key});

  @override
  State<MedicinesPage> createState() => _MedicinesPageState();
}

class _MedicinesPageState extends State<MedicinesPage> {
  static const _kMedicines = 'medicines';
  List<Medicine> _medicines = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kMedicines);
    if (raw != null) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _medicines = decoded
          .map((e) => Medicine.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_medicines.map((m) => m.toJson()).toList());
    await prefs.setString(_kMedicines, encoded);
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  Future<void> _openAddSheet() async {
    final nameController = TextEditingController();
    final quantityController = TextEditingController();
    TimeOfDay selectedTime = TimeOfDay.now();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                  color: _cardWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _inkMuted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Add Medicine',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _navy),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Medicine Name',
                        prefixIcon: const Icon(Icons.medication_rounded,
                            color: _indigo),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _indigo),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: quantityController,
                      decoration: InputDecoration(
                        labelText: 'Quantity (e.g. 1 tablet, 5 ml)',
                        prefixIcon: const Icon(Icons.numbers_rounded,
                            color: _indigo),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _indigo),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Time picker row
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: selectedTime,
                          builder: (ctx, child) => Theme(
                            data: Theme.of(ctx).copyWith(
                              colorScheme: const ColorScheme.light(
                                primary: _indigo,
                                onPrimary: Colors.white,
                                onSurface: _navy,
                              ),
                            ),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          setSheetState(() => selectedTime = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border:
                          Border.all(color: _inkMuted.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.access_time_rounded,
                                color: _indigo, size: 20),
                            const SizedBox(width: 12),
                            const Text('Reminder Time',
                                style: TextStyle(
                                    color: _inkMuted, fontSize: 14)),
                            const Spacer(),
                            Text(
                              _formatTime(selectedTime),
                              style: const TextStyle(
                                  color: _navy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _indigo,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: () async {
                          final name = nameController.text.trim();
                          final quantity = quantityController.text.trim();
                          if (name.isEmpty || quantity.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                  Text('Please fill in name and quantity')),
                            );
                            return;
                          }
                          setState(() {
                            _medicines.add(Medicine(
                              name: name,
                              quantity: quantity,
                              hour: selectedTime.hour,
                              minute: selectedTime.minute,
                            ));
                            _medicines.sort((a, b) =>
                                (a.hour * 60 + a.minute)
                                    .compareTo(b.hour * 60 + b.minute));
                          });
                          await _save();
                          if (!mounted) return;
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Save Reminder',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _deleteMedicine(int index) async {
    final removed = _medicines[index];
    setState(() => _medicines.removeAt(index));
    await _save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Removed ${removed.name}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _indigo,
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('Add Medicine',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            /// HEADER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_indigoDeep, _indigo],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white),
                      ),
                      const Spacer(),
                      const Icon(Icons.medication_liquid_rounded,
                          color: Colors.white, size: 20),
                      const SizedBox(width: 6),
                      const Text(
                        'Medicines',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Medicine Reminders',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Track your medicines and reminder times',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// LIST
            Expanded(
              child: _loading
                  ? const Center(
                  child: CircularProgressIndicator(color: _indigo))
                  : _medicines.isEmpty
                  ? _emptyState()
                  : ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                itemCount: _medicines.length,
                separatorBuilder: (_, __) =>
                const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final med = _medicines[index];
                  return _medicineCard(med, index);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _medicineCard(Medicine med, int index) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _indigoSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.medication_rounded,
                color: _indigo, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  med.name,
                  style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: _navy),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.numbers_rounded,
                        size: 13, color: _inkMuted),
                    const SizedBox(width: 4),
                    Text(med.quantity,
                        style: const TextStyle(
                            fontSize: 12.5, color: _inkMuted)),
                    const SizedBox(width: 12),
                    const Icon(Icons.access_time_rounded,
                        size: 13, color: _indigo),
                    const SizedBox(width: 4),
                    Text(
                      _formatTime(med.time),
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: _indigo,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _deleteMedicine(index),
            icon: const Icon(Icons.delete_outline_rounded,
                color: Color(0xFFFF4B6E)),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _indigoSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.medication_rounded,
                  color: _indigo, size: 38),
            ),
            const SizedBox(height: 18),
            const Text(
              'No medicines added yet',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _navy),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap "Add Medicine" to create your first reminder.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _inkMuted, fontSize: 13.5, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}