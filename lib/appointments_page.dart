import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_page.dart';
import 'profile_page.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with the other health pages.
// White cards on a soft lavender page, deep indigo primary, muted navy text.
// ---------------------------------------------------------------------------
const Color _pageBg = Color(0xFFF4F5FB);
const Color _cardWhite = Color(0xFFFFFFFF);
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _indigoSoft = Color(0xFFE8ECFE);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);

/// A booked appointment. Kept as a simple static list for now — move this
/// into SharedPreferences/Firestore if you want bookings to survive app
/// restarts or sync across devices.
class Appointment {
  final String doctorName;
  final String specialty;
  final DateTime date;
  final String timeSlot;

  Appointment({
    required this.doctorName,
    required this.specialty,
    required this.date,
    required this.timeSlot,
  });
}

class AppointmentState {
  static final List<Appointment> booked = [];
}

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  String _selectedSpecialty = 'All';

  // Live stream of real doctors — anyone who signed up with role == 'doctor'.
  // The approval filter has been removed so doctors appear without a manual
  // approval step. Re-add .where('approved', isEqualTo: true) if you build an
  // approval workflow later.
  final Stream<QuerySnapshot> _doctorsStream = FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: 'doctor')
      .snapshots();

  static const Map<String, Color> _specialtyColors = {
    'Cardiologist': Color(0xFFFF6B6B),
    'Dermatologist': Color(0xFFFFB74D),
    'Neurologist': Color(0xFF4DB6AC),
    'Orthopedic': Color(0xFF5C6BC0),
    'Pediatrician': Color(0xFF66BB6A),
    'Psychiatrist': Color(0xFF9575CD),
    'Gynecologist': Color(0xFFBA68C8),
    'General Physician': Color(0xFF4FC3F7),
    'ENT Specialist': Color(0xFFFF8A65),
    'Dentist': Color(0xFF5CDDEB),
  };

  Color _specialtyColor(String? specialty) {
    return _specialtyColors[specialty] ?? _indigo;
  }

  String _initialFor(String name) {
    final trimmed = name.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
  }

  Future<void> _openBookingSheet(String doctorId,
      Map<String, dynamic> doctor) async {
    DateTime selectedDate = DateTime.now();
    String? selectedSlot;
    const timeSlots = ['9:00 AM', '11:00 AM', '2:00 PM', '4:00 PM', '6:00 PM'];
    final next7Days = List.generate(7, (i) => DateTime.now().add(Duration(days: i)));
    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    final doctorName = doctor['fullName'] ?? 'Doctor';
    final specialization = doctor['specialization'] ?? 'General';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
              ),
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
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: _specialtyColor(specialization),
                        child: Text(
                          _initialFor(doctorName),
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(doctorName,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold, color: _navy)),
                            Text(specialization,
                                style: const TextStyle(fontSize: 13, color: _inkMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('Select a date',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14, color: _navy)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: next7Days.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final date = next7Days[index];
                        final isSelected = date.day == selectedDate.day &&
                            date.month == selectedDate.month;
                        return GestureDetector(
                          onTap: () => setSheetState(() => selectedDate = date),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 52,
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
                                    color: isSelected ? Colors.white70 : _inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${date.day}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected ? Colors.white : _navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('Select a time',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14, color: _navy)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: timeSlots.map((slot) {
                      final isSelected = selectedSlot == slot;
                      return GestureDetector(
                        onTap: () => setSheetState(() => selectedSlot = slot),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? _indigo : _pageBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? _indigo : _inkMuted.withValues(alpha: 0.2),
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
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _indigo,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      onPressed: selectedSlot == null
                          ? null
                          : () async {
                        final user =
                            FirebaseAuth.instance.currentUser;

                        // Pull the patient's profile so the doctor sees
                        // their name / gender / contact on the request.
                        String patientName = 'Patient';
                        String patientGender = 'Not specified';
                        String patientContact = 'Not provided';
                        if (user != null) {
                          try {
                            final profile = await FirebaseFirestore
                                .instance
                                .collection('users')
                                .doc(user.uid)
                                .get();
                            final p = profile.data();
                            if (p != null) {
                              patientName = p['fullName'] ??
                                  user.displayName ??
                                  'Patient';
                              patientGender =
                                  p['gender'] ?? 'Not specified';
                              patientContact =
                                  p['contact'] ?? 'Not provided';
                            }
                          } catch (_) {}
                        }

                        try {
                          await FirebaseFirestore.instance
                              .collection('appointments')
                              .add({
                            'doctorId': doctorId,
                            'doctorName': doctorName,
                            'specialty': specialization,
                            'patientId': user?.uid ?? '',
                            'patientName': patientName,
                            'patientGender': patientGender,
                            'patientContact': patientContact,
                            'requestedDate':
                            selectedDate.toIso8601String(),
                            'requestedSlot': selectedSlot,
                            'status': 'pending',
                            'venue': '',
                            'finalDate': '',
                            'finalSlot': '',
                            'createdAt':
                            FieldValue.serverTimestamp(),
                          });
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                              Text('Could not book: $e'),
                            ),
                          );
                          return;
                        }

                        setState(() {
                          AppointmentState.booked.add(
                            Appointment(
                              doctorName: doctorName,
                              specialty: specialization,
                              date: selectedDate,
                              timeSlot: selectedSlot!,
                            ),
                          );
                        });
                        if (!mounted) return;
                        Navigator.pop(sheetContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: _indigo,
                            content: Text(
                              'Request sent to $doctorName • ${weekdayLabels[selectedDate.weekday - 1]} ${selectedDate.day} at $selectedSlot',
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Confirm Booking',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _cancelAppointment(Appointment appointment) {
    setState(() => AppointmentState.booked.remove(appointment));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Cancelled appointment with ${appointment.doctorName}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<QuerySnapshot>(
          stream: _doctorsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _messageState(
                icon: Icons.wifi_off_rounded,
                message: 'Could not load doctors.\n${snapshot.error}',
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: _BeatingHeart());
            }

            final allDoctors = snapshot.data?.docs ?? [];

            final specialties = <String>{
              'All',
              for (final d in allDoctors)
                if ((d.data() as Map<String, dynamic>)['specialization'] != null)
                  (d.data() as Map<String, dynamic>)['specialization'] as String
            }.toList();

            final filteredDoctors = _selectedSpecialty == 'All'
                ? allDoctors
                : allDoctors.where((d) {
              final data = d.data() as Map<String, dynamic>;
              return data['specialization'] == _selectedSpecialty;
            }).toList();

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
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
                        const Text(
                          'Appointments',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Find and book doctors registered on SmartHealth',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 38,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: specialties.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final specialty = specialties[index];
                              final selected = specialty == _selectedSpecialty;
                              return GestureDetector(
                                onTap: () => setState(() => _selectedSpecialty = specialty),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    specialty,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: selected ? _indigo : Colors.white,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (AppointmentState.booked.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
                      child: Text(
                        'Upcoming Appointments',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 118,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        scrollDirection: Axis.horizontal,
                        itemCount: AppointmentState.booked.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final appointment = AppointmentState.booked[index];
                          return Container(
                            width: 220,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  _specialtyColor(appointment.specialty),
                                  _specialtyColor(appointment.specialty).withValues(alpha: 0.75),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        appointment.doctorName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => _cancelAppointment(appointment),
                                      child: const Icon(Icons.close_rounded,
                                          color: Colors.white70, size: 18),
                                    ),
                                  ],
                                ),
                                Text(
                                  appointment.specialty,
                                  style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                                ),
                                const Spacer(),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded,
                                        color: Colors.white, size: 13),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${weekdayLabels[appointment.date.weekday - 1]} ${appointment.date.day} • ${appointment.timeSlot}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: const Padding(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
                    child: Text(
                      'Available Doctors',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                  ),
                ),
                if (filteredDoctors.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.medical_services_outlined,
                                size: 44, color: _inkMuted.withValues(alpha: 0.6)),
                            const SizedBox(height: 12),
                            Text(
                              allDoctors.isEmpty
                                  ? 'No approved doctors yet.'
                                  : 'No doctors found for this specialty.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _inkMuted, fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (context, index) {
                          final doc = filteredDoctors[index];
                          final doctor = doc.data() as Map<String, dynamic>;

                          final name = doctor['fullName'] ?? 'Doctor';
                          final specialization = doctor['specialization'] ?? 'General';
                          final email = doctor['email'] ?? 'Not provided';
                          final hospital = doctor['hospital'] ?? 'Not provided';
                          final experience = doctor['experience']?.toString() ?? '—';
                          final approved = doctor['approved'] == true;
                          final color = _specialtyColor(specialization);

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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: color.withValues(alpha: 0.15),
                                      child: Text(
                                        _initialFor(name),
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 20,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: _navy,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              specialization,
                                              style: TextStyle(
                                                color: color,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: (approved
                                            ? const Color(0xFF4CAF50)
                                            : _inkMuted)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            approved
                                                ? Icons.verified_rounded
                                                : Icons.hourglass_top_rounded,
                                            size: 13,
                                            color: approved
                                                ? const Color(0xFF4CAF50)
                                                : _inkMuted,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            approved ? 'Verified' : 'Pending',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: approved
                                                  ? const Color(0xFF4CAF50)
                                                  : _inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Icon(Icons.local_hospital_rounded,
                                        size: 15, color: _inkMuted),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(hospital,
                                          style: const TextStyle(
                                              fontSize: 12.5, color: _navy),
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                    const SizedBox(width: 10),
                                    Icon(Icons.timeline_rounded,
                                        size: 15, color: _inkMuted),
                                    const SizedBox(width: 4),
                                    Text('$experience yrs',
                                        style: const TextStyle(
                                            fontSize: 12.5, color: _navy)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(Icons.email_rounded, size: 15, color: _inkMuted),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        email,
                                        style: const TextStyle(fontSize: 12.5, color: _navy),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _indigo,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14)),
                                      elevation: 0,
                                    ),
                                    onPressed: () =>
                                        _openBookingSheet(doc.id, doctor),
                                    icon: const Icon(Icons.calendar_month_rounded,
                                        color: Colors.white, size: 18),
                                    label: const Text(
                                      'Book Appointment',
                                      style: TextStyle(
                                          color: Colors.white, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        childCount: filteredDoctors.length,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: _bottomNav(context),
    );
  }

  Widget _messageState({required IconData icon, required String message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: _inkMuted.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _inkMuted, fontSize: 14, height: 1.4),
            ),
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
          currentIndex: 1,
          backgroundColor: _cardWhite,
          selectedItemColor: _indigo,
          unselectedItemColor: _inkMuted,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedFontSize: 12,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.calendar_today_rounded), label: 'Appointments'),
            BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
          onTap: (index) {
            if (index == 0) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const HomePage()),
              );
            } else if (index == 2) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              );
            }
          },
        ),
      ),
    );
  }
}

/// A heart that gently scales in and out like a heartbeat — used as the
/// loading indicator instead of a plain spinner.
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
        final t = (_scale.value - 0.82) / (1.12 - 0.82); // 0..1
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
            child: const Icon(Icons.favorite_rounded,
                color: _indigo, size: 34),
          ),
        );
      },
    );
  }
}