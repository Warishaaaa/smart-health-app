import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login.dart';
import 'doctor_profile_page.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with the rest of the app.
// ---------------------------------------------------------------------------
const Color _pageBg = Color(0xFFF4F5FB);
const Color _cardWhite = Color(0xFFFFFFFF);
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _indigoSoft = Color(0xFFE8ECFE);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);
const Color _emergencyRed = Color(0xFFFF4B6E);
const Color _acceptGreen = Color(0xFF33B79A);

/// A mock emergency case. In production these would come from a Firestore
/// 'emergencies' collection; here they're sample notifications a doctor can
/// attend if they're available.
class EmergencyCase {
  final String patient;
  final String condition;
  final String location;
  final String minutesAgo;

  const EmergencyCase({
    required this.patient,
    required this.condition,
    required this.location,
    required this.minutesAgo,
  });
}

/// Which section of the doctor's list is currently shown.
enum DoctorFilter { emergency, pending, accepted, completed }

class DoctorHomePage extends StatefulWidget {
  const DoctorHomePage({super.key});

  @override
  State<DoctorHomePage> createState() => _DoctorHomePageState();
}

class _DoctorHomePageState extends State<DoctorHomePage> {
  final String? _doctorId = FirebaseAuth.instance.currentUser?.uid;
  String _doctorName = 'Doctor';
  String _specialty = 'Specialist';

  DoctorFilter _filter = DoctorFilter.pending;

  // Sample emergency notifications (mock data).
  final List<EmergencyCase> _emergencies = const [
    EmergencyCase(
      patient: 'Ali Raza',
      condition: 'Chest pain, shortness of breath',
      location: 'City General Hospital, ER',
      minutesAgo: '2 min ago',
    ),
    EmergencyCase(
      patient: 'Sara Khan',
      condition: 'Severe allergic reaction',
      location: 'Downtown Clinic',
      minutesAgo: '9 min ago',
    ),
  ];

  final Set<int> _dismissedEmergencies = {};

  @override
  void initState() {
    super.initState();
    _loadDoctor();
  }

  Future<void> _loadDoctor() async {
    if (_doctorId == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_doctorId)
          .get();
      final d = doc.data();
      if (d != null && mounted) {
        setState(() {
          _doctorName = d['fullName'] ?? 'Doctor';
          _specialty = d['specialization'] ?? 'Specialist';
        });
      }
    } catch (_) {}
  }

  Stream<QuerySnapshot> get _appointmentsStream => FirebaseFirestore.instance
      .collection('appointments')
      .where('doctorId', isEqualTo: _doctorId)
      .snapshots();

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
    );
  }

  // ==========================================================================
  // APPOINTMENT ACTION SHEET — accept as-is, or reschedule (pick time) + venue
  // ==========================================================================
  Future<void> _openAppointmentSheet(
      String docId, Map<String, dynamic> appt) async {
    final requestedDate =
        DateTime.tryParse(appt['requestedDate'] ?? '') ?? DateTime.now();
    final requestedSlot = appt['requestedSlot'] ?? '';
    final patientName = appt['patientName'] ?? 'Patient';
    final patientGender = appt['patientGender'] ?? 'Not specified';
    final patientContact = appt['patientContact'] ?? 'Not provided';

    DateTime chosenDate = requestedDate;
    String chosenSlot = requestedSlot;
    final venueController =
    TextEditingController(text: appt['venue'] ?? '');

    const timeSlots = ['9:00 AM', '11:00 AM', '2:00 PM', '4:00 PM', '6:00 PM'];
    final next7Days =
    List.generate(7, (i) => DateTime.now().add(Duration(days: i)));
    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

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
                child: SingleChildScrollView(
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
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: _indigoSoft,
                            child: Text(
                              patientName.isNotEmpty
                                  ? patientName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                  color: _indigo,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(patientName,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: _navy)),
                                const SizedBox(height: 2),
                                Text('$patientGender • $patientContact',
                                    style: const TextStyle(
                                        fontSize: 12.5, color: _inkMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _pageBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_rounded,
                                color: _indigo, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Requested: ${weekdayLabels[requestedDate.weekday - 1]} ${requestedDate.day} ${_monthName(requestedDate.month)} • $requestedSlot',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: _navy,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('Confirm or choose another time',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _navy)),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 66,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: next7Days.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final date = next7Days[index];
                            final isSelected = date.day == chosenDate.day &&
                                date.month == chosenDate.month;
                            return GestureDetector(
                              onTap: () =>
                                  setSheetState(() => chosenDate = date),
                              child: Container(
                                width: 50,
                                decoration: BoxDecoration(
                                  color: isSelected ? _indigo : _pageBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      weekdayLabels[date.weekday - 1],
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isSelected
                                            ? Colors.white70
                                            : _inkMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${date.day}',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color:
                                        isSelected ? Colors.white : _navy,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: timeSlots.map((slot) {
                          final isSelected = chosenSlot == slot;
                          return GestureDetector(
                            onTap: () =>
                                setSheetState(() => chosenSlot = slot),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected ? _indigo : _pageBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? _indigo
                                      : _inkMuted.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                slot,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? Colors.white : _navy,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: venueController,
                        decoration: InputDecoration(
                          labelText: 'Venue (clinic / room / address)',
                          labelStyle: const TextStyle(color: _inkMuted),
                          prefixIcon: const Icon(Icons.location_on_rounded,
                              color: _indigo),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _indigo),
                          ),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _acceptGreen,
                                side: const BorderSide(color: _acceptGreen),
                                padding:
                                const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () async {
                                await _resolveAppointment(
                                  docId,
                                  status: 'accepted',
                                  finalDate: requestedDate,
                                  finalSlot: requestedSlot,
                                  venue: venueController.text.trim(),
                                );
                                if (context.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                              },
                              child: const Text('Accept as requested',
                                  style:
                                  TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _indigo,
                                elevation: 0,
                                padding:
                                const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () async {
                                await _resolveAppointment(
                                  docId,
                                  status: 'rescheduled',
                                  finalDate: chosenDate,
                                  finalSlot: chosenSlot,
                                  venue: venueController.text.trim(),
                                );
                                if (context.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                              },
                              child: const Text('Confirm new time',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _resolveAppointment(
      String docId, {
        required String status,
        required DateTime finalDate,
        required String finalSlot,
        required String venue,
      }) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(docId)
          .update({
        'status': status,
        'finalDate': finalDate.toIso8601String(),
        'finalSlot': finalSlot,
        'venue': venue,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _acceptGreen,
          content: Text(status == 'accepted'
              ? 'Appointment accepted'
              : 'New time confirmed'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update: $e')),
      );
    }
  }

  Future<void> _markCompleted(String docId, String patientName) async {
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(docId)
          .update({'status': 'completed'});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _acceptGreen,
          content: Text('Appointment with $patientName completed'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update: $e')),
      );
    }
  }

  Future<void> _deleteAppointment(String docId, String patientName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Appointment',
            style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        content: Text(
          'Delete the appointment request from $patientName? This cannot be undone.',
          style: const TextStyle(color: _inkMuted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: _inkMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _emergencyRed,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child:
            const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(docId)
          .delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Appointment from $patientName deleted'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete: $e')),
      );
    }
  }

  String _monthName(int m) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[m - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      bottomNavigationBar: _bottomNav(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ---- HEADER ----
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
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
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        child: Text(
                          _doctorName.isNotEmpty
                              ? _doctorName[0].toUpperCase()
                              : 'D',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dr. $_doctorName',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _specialty,
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: const CircleBorder(),
                        child: IconButton(
                          icon: const Icon(Icons.logout_rounded,
                              color: Colors.white, size: 20),
                          onPressed: _logout,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: _calendarRow(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ---- FILTER CHIPS ----
            _filterChips(),

            const SizedBox(height: 6),

            // ---- LIST ----
            Expanded(child: _filteredList()),
          ],
        ),
      ),
    );
  }

  Widget _filterChips() {
    Widget chip(String label, DoctorFilter value, {int? count}) {
      final selected = _filter == value;
      return GestureDetector(
        onTap: () => setState(() => _filter = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? _indigo : _cardWhite,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _indigo.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : _navy,
                ),
              ),
              if (count != null && count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.25)
                        : _emergencyRed,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('$count',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final activeEmergencies =
        _emergencies.length - _dismissedEmergencies.length;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          chip('Emergency', DoctorFilter.emergency,
              count: activeEmergencies > 0 ? activeEmergencies : null),
          const SizedBox(width: 10),
          chip('Pending', DoctorFilter.pending),
          const SizedBox(width: 10),
          chip('Accepted', DoctorFilter.accepted),
          const SizedBox(width: 10),
          chip('Completed', DoctorFilter.completed),
        ],
      ),
    );
  }

  Widget _filteredList() {
    if (_filter == DoctorFilter.emergency) {
      return _emergencyList();
    }
    return _appointmentList(_filter);
  }

  // ---- EMERGENCY (mock) ----
  Widget _emergencyList() {
    final active = <int>[];
    for (int i = 0; i < _emergencies.length; i++) {
      if (!_dismissedEmergencies.contains(i)) active.add(i);
    }
    if (active.isEmpty) {
      return _emptyBox('No active emergency cases.');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: active.map((i) => _emergencyCard(i, _emergencies[i])).toList(),
    );
  }

  // ---- APPOINTMENTS (Firestore), filtered by the selected chip ----
  Widget _appointmentList(DoctorFilter filter) {
    if (_doctorId == null) {
      return _emptyBox('Not signed in as a doctor.');
    }
    return StreamBuilder<QuerySnapshot>(
      stream: _appointmentsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _emptyBox('Could not load appointments.\n${snapshot.error}');
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: _BeatingHeart());
        }

        var docs = snapshot.data?.docs ?? [];

        // Match each chip to the appointment status(es) it shows.
        docs = docs.where((d) {
          final status =
              (d.data() as Map<String, dynamic>)['status'] ?? 'pending';
          switch (filter) {
            case DoctorFilter.pending:
              return status == 'pending';
            case DoctorFilter.accepted:
              return status == 'accepted' || status == 'rescheduled';
            case DoctorFilter.completed:
              return status == 'completed';
            default:
              return false;
          }
        }).toList();

        if (docs.isEmpty) {
          String msg;
          switch (filter) {
            case DoctorFilter.pending:
              msg = 'No pending requests.';
              break;
            case DoctorFilter.accepted:
              msg = 'No accepted appointments.';
              break;
            case DoctorFilter.completed:
              msg = 'No completed appointments yet.';
              break;
            default:
              msg = 'Nothing here.';
          }
          return _emptyBox(msg);
        }

        docs.sort((a, b) {
          final da = (a.data() as Map<String, dynamic>)['createdAt'];
          final db = (b.data() as Map<String, dynamic>)['createdAt'];
          if (da is Timestamp && db is Timestamp) return db.compareTo(da);
          return 0;
        });

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: docs.map((doc) {
            final appt = doc.data() as Map<String, dynamic>;
            return _appointmentCard(doc.id, appt, filter);
          }).toList(),
        );
      },
    );
  }

  Widget _calendarRow() {
    final today = DateTime.now();
    final sunday = today.subtract(Duration(days: today.weekday % 7));
    final days = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        final date = sunday.add(Duration(days: index));
        final isToday = date.day == today.day &&
            date.month == today.month &&
            date.year == today.year;

        return Column(
          children: [
            Text(
              days[index],
              style: TextStyle(
                color: isToday ? Colors.white : Colors.white60,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: isToday ? Colors.white : Colors.transparent,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(9),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  color: isToday ? _indigo : Colors.white70,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _emergencyCard(int index, EmergencyCase e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _emergencyRed.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: _emergencyRed.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _emergencyRed.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.local_hospital_rounded,
                    color: _emergencyRed, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.patient,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _navy)),
                    Text(e.minutesAgo,
                        style: const TextStyle(
                            fontSize: 11.5, color: _inkMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 15, color: _emergencyRed),
              const SizedBox(width: 6),
              Expanded(
                child: Text(e.condition,
                    style: const TextStyle(fontSize: 13, color: _navy)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.location_on_rounded,
                  size: 15, color: _inkMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(e.location,
                    style:
                    const TextStyle(fontSize: 12.5, color: _inkMuted)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _inkMuted,
                    side: BorderSide(color: _inkMuted.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () =>
                      setState(() => _dismissedEmergencies.add(index)),
                  child: const Text('Dismiss'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _emergencyRed,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    setState(() => _dismissedEmergencies.add(index));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: _emergencyRed,
                        content: Text('You are attending ${e.patient}'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 18),
                  label: const Text('Attend',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _appointmentCard(
      String docId, Map<String, dynamic> appt, DoctorFilter filter) {
    final patientName = appt['patientName'] ?? 'Patient';
    final patientGender = appt['patientGender'] ?? 'Not specified';
    final patientContact = appt['patientContact'] ?? 'Not provided';
    final status = appt['status'] ?? 'pending';
    final requestedDate =
        DateTime.tryParse(appt['requestedDate'] ?? '') ?? DateTime.now();
    final requestedSlot = appt['requestedSlot'] ?? '';
    final venue = appt['venue'] ?? '';
    final finalDate = DateTime.tryParse(appt['finalDate'] ?? '');
    final finalSlot = appt['finalSlot'] ?? '';

    Color statusColor;
    String statusLabel;
    switch (status) {
      case 'accepted':
        statusColor = _acceptGreen;
        statusLabel = 'Accepted';
        break;
      case 'rescheduled':
        statusColor = _indigo;
        statusLabel = 'Rescheduled';
        break;
      case 'completed':
        statusColor = _inkMuted;
        statusLabel = 'Completed';
        break;
      default:
        statusColor = const Color(0xFFFF9F43);
        statusLabel = 'Pending';
    }

    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final shownDate = finalDate ?? requestedDate;
    final shownSlot = status == 'pending' ? requestedSlot : finalSlot;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _indigoSoft,
                child: Text(
                  patientName.isNotEmpty
                      ? patientName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                      color: _indigo,
                      fontWeight: FontWeight.bold,
                      fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(patientName,
                        style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: _navy)),
                    const SizedBox(height: 2),
                    Text('$patientGender • $patientContact',
                        style:
                        const TextStyle(fontSize: 12, color: _inkMuted)),
                  ],
                ),
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(statusLabel,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.event_rounded, size: 15, color: _indigo),
              const SizedBox(width: 6),
              Text(
                '${weekdayLabels[shownDate.weekday - 1]} ${shownDate.day} ${_monthName(shownDate.month)} • $shownSlot',
                style: const TextStyle(
                    fontSize: 12.5,
                    color: _navy,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
          if (venue.toString().trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on_rounded,
                    size: 15, color: _inkMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(venue,
                      style:
                      const TextStyle(fontSize: 12.5, color: _inkMuted),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),

          // Action row depends on which list we're in.
          if (filter == DoctorFilter.completed)
            const SizedBox.shrink()
          else if (filter == DoctorFilter.pending)
          // Pending → Delete (removes from Firestore) + Review & Respond
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _emergencyRed,
                      side: const BorderSide(color: _emergencyRed),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _deleteAppointment(docId, patientName),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _indigo,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _openAppointmentSheet(docId, appt),
                    child: const Text('Review',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            )
          else
          // Accepted → Manage (edit) + Complete
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _indigo,
                      side: BorderSide(color: _indigo.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _openAppointmentSheet(docId, appt),
                    child: const Text('Manage',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _acceptGreen,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _markCompleted(docId, patientName),
                    icon: const Icon(Icons.check_circle_rounded,
                        color: Colors.white, size: 18),
                    label: const Text('Complete',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _emptyBox(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_rounded,
                size: 44, color: _inkMuted.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _inkMuted, fontSize: 13.5)),
          ],
        ),
      ),
    );
  }

  Widget _bottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BottomNavigationBar(
          currentIndex: 0,
          backgroundColor: _cardWhite,
          selectedItemColor: _indigo,
          unselectedItemColor: _inkMuted,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedFontSize: 12,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
          onTap: (index) {
            if (index == 1) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DoctorProfilePage()),
              );
            }
          },
        ),
      ),
    );
  }
}

/// A heart that gently scales in and out like a heartbeat — loading indicator.
class _BeatingHeart extends StatefulWidget {
  const _BeatingHeart();

  @override
  State<_BeatingHeart> createState() => _BeatingHeartState();
}

class _BeatingHeartState extends State<_BeatingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(begin: 0.82, end: 1.12)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      builder: (context, child) {
        final t = (_scale.value - 0.82) / (1.12 - 0.82);
        return Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _indigoSoft.withValues(alpha: 0.35 + 0.25 * t),
          ),
          child: Transform.scale(
            scale: _scale.value,
            child:
            const Icon(Icons.favorite_rounded, color: _indigo, size: 34),
          ),
        );
      },
    );
  }
}