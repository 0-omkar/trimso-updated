import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'barber_shop_details_page.dart';
import 'profile_page.dart';
import 'opening_hours_editor.dart';
import 'owner_moderation_tracker.dart';
import 'promotion_page.dart';
import 'package:audioplayers/audioplayers.dart';

const Color accentOrange = Color(0xFF147D73);
const Color bgLight = Color(0xFFF8FAFC);
const Color textDark = Color(0xFF1E293B);
const Color textGray = Color(0xFF64748B);
const Color borderLight = Color(0xFFE2E8F0);
const Color cardBg = Colors.white;

class OwnerHomePage extends StatefulWidget {
  const OwnerHomePage({super.key});

  @override
  State<OwnerHomePage> createState() => _OwnerHomePageState();
}

class _OwnerHomePageState extends State<OwnerHomePage> {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();

  List<Map<String, dynamic>> _allShops = [];
  Map<String, dynamic>? _selectedShop;
  bool _isLoadingShops = true;

  @override
  void initState() {
    super.initState();
    _loadAllShops();
  }

  Future<void> _loadAllShops() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final response = await Supabase.instance.client
          .from('barber_shops')
          .select()
          .eq('owner_id', userId)
          .order('created_at');

      final List<Map<String, dynamic>> shops =
          List<Map<String, dynamic>>.from(response);

      if (mounted) {
        setState(() {
          _allShops = shops;
          _selectedShop = shops.isNotEmpty ? shops.first : null;
          _isLoadingShops = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading shops: $e");
      if (mounted) setState(() => _isLoadingShops = false);
    }
  }

  void _changeShop(Map<String, dynamic> newShop) {
    setState(() => _selectedShop = newShop);
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    _pageController.jumpToPage(index);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingShops) {
      return const Scaffold(
        body:
            Center(child: SpinKitPulsingGrid(color: accentOrange, size: 50.0)),
      );
    }

    return Scaffold(
      backgroundColor: bgLight,
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _selectedShop == null
              ? _NoShopView(onRefresh: _loadAllShops)
              : _DashboardTab(
                  selectedShop: _selectedShop!,
                  allShops: _allShops,
                  onShopChanged: _changeShop,
                  onRefresh: _loadAllShops,
                ),
          _selectedShop == null
              ? _NoShopView(onRefresh: _loadAllShops)
              : _AcceptedBookingsTab(selectedShop: _selectedShop!),
          _selectedShop == null
              ? _NoShopView(onRefresh: _loadAllShops)
              : _MyShopTab(
                  selectedShop: _selectedShop!,
                  onRefresh: _loadAllShops,
                ),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          backgroundColor: cardBg,
          selectedItemColor: accentOrange,
          unselectedItemColor: textGray,
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedLabelStyle: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(fontSize: 11),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Requests',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month_outlined),
              activeIcon: Icon(Icons.calendar_month),
              label: 'Schedule',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront),
              label: 'My Shop',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _NoShopView extends StatelessWidget {
  final VoidCallback onRefresh;

  const _NoShopView({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: accentOrange.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.storefront_rounded,
                    size: 72, color: accentOrange),
              ),
              const SizedBox(height: 24),
              Text(
                "No Salon Yet",
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Create your barber shop to start receiving bookings",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  color: textGray,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                icon: const Icon(Icons.add_business_rounded, size: 20),
                label: Text(
                  "Create Shop",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentOrange,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const BarberShopDetailsPage()),
                  ).then((_) => onRefresh());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardTab extends StatefulWidget {
  final Map<String, dynamic> selectedShop;
  final List<Map<String, dynamic>> allShops;
  final Function(Map<String, dynamic>) onShopChanged;
  final VoidCallback onRefresh;

  const _DashboardTab({
    required this.selectedShop,
    required this.allShops,
    required this.onShopChanged,
    required this.onRefresh,
  });

  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _bookings = [];
  bool _isBookingsLoading = false;
  late bool _isShopOpen;
  final TextEditingController _offerCtrl = TextEditingController();

  final AudioPlayer _audioPlayer = AudioPlayer();
  RealtimeChannel? _bookingChannel;
  bool _isRinging = false;

  @override
  void initState() {
    super.initState();
    _initShopData();
    _setupRealtime();
    _audioPlayer.setReleaseMode(ReleaseMode.loop);
  }

  @override
  void dispose() {
    _bookingChannel?.unsubscribe();
    _stopRinging();
    _audioPlayer.dispose();
    _offerCtrl.dispose();
    super.dispose();
  }

  void _setupRealtime() {
    final shopId = widget.selectedShop['id'];
    _bookingChannel = Supabase.instance.client
        .channel('bookings_shop_$shopId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'salon_id',
            value: widget.selectedShop['id'],
          ),
          callback: (payload) {
            debugPrint("Realtime change: ${payload.eventType}");
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              if (payload.eventType == PostgresChangeEvent.insert) {
                final newBooking = Map<String, dynamic>.from(payload.newRecord);
                if (newBooking['status'] == 'pending') {
                  _loadBookingsForShop(widget.selectedShop['id']);
                  _startRinging();
                  _showIncomingBookingAlert(newBooking);
                }
              } else if (payload.eventType == PostgresChangeEvent.update) {
                _loadBookingsForShop(widget.selectedShop['id']);
                _checkPendingAndStopRinging();
              } else if (payload.eventType == PostgresChangeEvent.delete) {
                _loadBookingsForShop(widget.selectedShop['id']);
              }
            });
          },
        )
        .subscribe();
  }

  void _showIncomingBookingAlert(Map<String, dynamic> booking) {
    final dt = DateTime.tryParse(booking['booking_date'] ?? '')?.toLocal();
    final timeStr = dt != null ? DateFormat('d MMM • h:mm a').format(dt) : '—';
    final serviceName = booking['service_name'] ?? 'Service';
    final price = booking['price'] ?? 0;

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (dialogCtx) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: accentOrange.withValues(alpha: 0.3),
                  blurRadius: 40,
                  spreadRadius: 4,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accentOrange, Color(0xFF0D5C54)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.notifications_active_rounded,
                          color: Colors.white, size: 36),
                      const SizedBox(height: 8),
                      Text(
                        'New Booking Request!',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                      Text(
                        widget.selectedShop['name'] ?? '',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      _alertDetailRow(
                          Icons.content_cut_rounded, 'Service', serviceName),
                      const SizedBox(height: 12),
                      _alertDetailRow(
                          Icons.schedule_rounded, 'Date & Time', timeStr),
                      const SizedBox(height: 12),
                      _alertDetailRow(Icons.currency_rupee_rounded, 'Amount',
                          '₹${price.toString()}'),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(dialogCtx).pop();
                                _updateBookingStatus(booking['id'], 'rejected');
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border:
                                      Border.all(color: Colors.red.shade200),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.cancel_rounded,
                                        color: Colors.red.shade600, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Reject',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: Colors.red.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(dialogCtx).pop();
                                _updateBookingStatus(booking['id'], 'accepted');
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [accentOrange, Color(0xFF0D5C54)],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.check_circle_rounded,
                                        color: Colors.white, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Accept',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _alertDetailRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bgLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentOrange, size: 20),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(fontSize: 11, color: textGray),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _startRinging() async {
    if (_isRinging) return;
    setState(() => _isRinging = true);
    debugPrint("🔔 Starting ringing...");
    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(UrlSource(
        'https://cdn.pixabay.com/download/audio/2021/08/09/audio_3eces7e4fc.mp3?filename=notification-sound-7062.mp3',
      ));
      debugPrint("🔔 Audio started successfully");
    } catch (e) {
      debugPrint("❌ Error playing primary sound: $e");
      try {
        await _audioPlayer.play(UrlSource(
          'https://www.soundjay.com/buttons/sounds/beep-07a.mp3',
        ));
      } catch (e2) {
        debugPrint("❌ Fallback audio also failed: $e2");
      }
    }
  }

  void _stopRinging() async {
    if (_isRinging) {
      setState(() => _isRinging = false);
      try {
        await _audioPlayer.stop();
      } catch (e) {
        debugPrint("Error stopping sound: $e");
      }
    }
  }

  Future<void> _checkPendingAndStopRinging() async {
    final pendingCountRes = await Supabase.instance.client
        .from('bookings')
        .select('id')
        .eq('salon_id', widget.selectedShop['id'])
        .eq('status', 'pending');

    final count = (pendingCountRes as List).length;
    if (count == 0) {
      _stopRinging();
    }
  }

  @override
  void didUpdateWidget(covariant _DashboardTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedShop['id'] != widget.selectedShop['id']) {
      _bookingChannel?.unsubscribe();
      _stopRinging();
      _initShopData();
      _setupRealtime();
    }
  }

  void _initShopData() {
    setState(() {
      _isShopOpen = widget.selectedShop['is_open'] ?? false;
      _offerCtrl.text = widget.selectedShop['today_offer'] ?? '';
    });
    _loadBookingsForShop(widget.selectedShop['id']);
  }

  Future<void> _loadBookingsForShop(int shopId) async {
    setState(() => _isBookingsLoading = true);

    try {
      final bookingsRes = await Supabase.instance.client
          .from('bookings')
          .select()
          .eq('salon_id', shopId)
          .eq('status', 'pending')
          .order('booking_date');

      final rawBookings = List<Map<String, dynamic>>.from(bookingsRes);

      List<Map<String, dynamic>> merged = [];
      if (rawBookings.isNotEmpty) {
        final userIds = rawBookings.map((b) => b['user_id']).toSet().toList();
        final profilesRes = await Supabase.instance.client
            .from('profiles')
            .select()
            .filter('id', 'in', userIds);

        final profiles = List<Map<String, dynamic>>.from(profilesRes);

        merged = rawBookings.map((b) {
          final profile = profiles.firstWhere(
            (p) => p['id'] == b['user_id'],
            orElse: () => <String, dynamic>{},
          );
          return {...b, 'customer': profile};
        }).toList();
      }

      if (mounted) {
        setState(() {
          _bookings = merged;
          _isBookingsLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Bookings load error: $e");
      if (mounted) setState(() => _isBookingsLoading = false);
    }
  }

  Future<void> _updateBookingStatus(int bookingId, String status) async {
    try {
      await Supabase.instance.client
          .from('bookings')
          .update({'status': status}).eq('id', bookingId);

      final booking = _bookings.firstWhere((b) => b['id'] == bookingId);
      final customerId = booking['user_id'];
      final salonId = booking['salon_id'];

      await Supabase.instance.client.from('inbox_messages').insert({
        'user_id': customerId,
        'salon_id': salonId,
        'booking_id': bookingId,
        'title': status == 'accepted'
            ? 'Appointment Accepted'
            : 'Appointment Rejected',
        'message': status == 'accepted'
            ? 'Your appointment at ${widget.selectedShop['name']} is confirmed.'
            : 'Unfortunately your booking was not accepted.',
        'type': status == 'accepted' ? 'booking_accepted' : 'booking_rejected',
        'is_read': false,
      });

      try {
        await Supabase.instance.client.functions
            .invoke('send-push-notification', body: {
          'user_id': customerId,
          'title': status == 'accepted'
              ? 'Appointment Accepted'
              : 'Appointment Rejected',
          'body': status == 'accepted'
              ? 'Your booking at ${widget.selectedShop['name']} is confirmed!'
              : 'Your booking at ${widget.selectedShop['name']} was declined.',
          'type':
              status == 'accepted' ? 'booking_accepted' : 'booking_rejected',
          'booking_id': bookingId,
        });
      } catch (e) {
        debugPrint("Push notification error: $e");
      }

      setState(() {
        _bookings.removeWhere((b) => b['id'] == bookingId);
      });

      _checkPendingAndStopRinging();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'accepted' ? 'Accepted!' : 'Rejected'),
            backgroundColor: status == 'accepted' ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint("Status update error: $e");
    }
  }

  Future<void> _toggleStatus(bool value) async {
    setState(() => _isShopOpen = value);
    await Supabase.instance.client
        .from('barber_shops')
        .update({'is_open': value}).eq('id', widget.selectedShop['id']);
  }

  void _showShopSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Select Salon",
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ...widget.allShops.map((shop) {
                      final isSelected =
                          shop['id'] == widget.selectedShop['id'];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        leading: CircleAvatar(
                          backgroundColor: isSelected
                              ? accentOrange.withValues(alpha: 0.15)
                              : borderLight,
                          child: Text(
                            shop['name'][0].toUpperCase(),
                            style: TextStyle(
                              color: isSelected ? accentOrange : textGray,
                            ),
                          ),
                        ),
                        title: Text(
                          shop['name'],
                          style: GoogleFonts.poppins(
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? accentOrange : textDark,
                          ),
                        ),
                        onTap: () {
                          widget.onShopChanged(shop);
                          Navigator.pop(context);
                        },
                      );
                    }),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: accentOrange.withValues(alpha: 0.1),
                        child: const Icon(Icons.add_business_rounded,
                            color: accentOrange),
                      ),
                      title: Text(
                        "Add New Salon",
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: textDark,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const BarberShopDetailsPage()),
                        ).then((_) => widget.onRefresh());
                      },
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: GestureDetector(
          onTap: _showShopSelector,
          child: Row(
            children: [
              Text(
                "Salon: ",
                style: GoogleFonts.poppins(fontSize: 14, color: textGray),
              ),
              Flexible(
                child: Text(
                  widget.selectedShop['name'] ?? '—',
                  style: GoogleFonts.poppins(
                    color: textDark,
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  color: accentOrange, size: 22),
            ],
          ),
        ),
        actions: [
          if (_isRinging)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(Icons.notifications_active_rounded,
                      color: Colors.orange.shade700, size: 28),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: accentOrange,
        onRefresh: () => _loadBookingsForShop(widget.selectedShop['id']),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isRinging)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade700, Colors.orange.shade500],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active_rounded,
                          color: Colors.white, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Incoming booking requests are waiting!',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Shop Status",
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isShopOpen ? "Accepting bookings" : "Offline",
                          style: GoogleFonts.poppins(
                              fontSize: 13, color: textGray),
                        ),
                      ],
                    ),
                    Switch.adaptive(
                      value: _isShopOpen,
                      activeColor: accentOrange,
                      inactiveTrackColor: Colors.grey.shade300,
                      onChanged: _toggleStatus,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        "New Booking Requests",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: textDark,
                        ),
                      ),
                      if (_bookings.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.orange,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_bookings.length}',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  IconButton(
                    icon:
                        const Icon(Icons.refresh_rounded, color: accentOrange),
                    onPressed: () =>
                        _loadBookingsForShop(widget.selectedShop['id']),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_isBookingsLoading)
                const Center(
                    child: SpinKitPulsingGrid(color: accentOrange, size: 50.0))
              else if (_bookings.isEmpty)
                _buildEmptyState(
                    "No pending requests", Icons.hourglass_empty_rounded)
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _bookings.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, i) {
                    return _BookingCard(
                      booking: _bookings[i],
                      onAccept: () =>
                          _updateBookingStatus(_bookings[i]['id'], 'accepted'),
                      onReject: () =>
                          _updateBookingStatus(_bookings[i]['id'], 'rejected'),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            Icon(icon, size: 64, color: textGray.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.poppins(fontSize: 16, color: textGray),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcceptedBookingsTab extends StatefulWidget {
  final Map<String, dynamic> selectedShop;
  const _AcceptedBookingsTab({required this.selectedShop});

  @override
  State<_AcceptedBookingsTab> createState() => _AcceptedBookingsTabState();
}

class _AcceptedBookingsTabState extends State<_AcceptedBookingsTab> {
  List<Map<String, dynamic>> _acceptedBookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAcceptedBookings();
  }

  @override
  void didUpdateWidget(covariant _AcceptedBookingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedShop['id'] != widget.selectedShop['id']) {
      _fetchAcceptedBookings();
    }
  }

  Future<void> _fetchAcceptedBookings() async {
    setState(() => _isLoading = true);
    try {
      final res = await Supabase.instance.client
          .from('bookings')
          .select('*, barber_shops(name)')
          .eq('salon_id', widget.selectedShop['id'])
          .eq('status', 'accepted')
          .order('booking_date');

      final raw = List<Map<String, dynamic>>.from(res);

      List<Map<String, dynamic>> merged = [];
      if (raw.isNotEmpty) {
        final userIds = raw.map((b) => b['user_id']).toSet().toList();
        final profiles = List<Map<String, dynamic>>.from(
          await Supabase.instance.client
              .from('profiles')
              .select()
              .filter('id', 'in', userIds),
        );

        merged = raw.map((b) {
          final p = profiles.firstWhere((p) => p['id'] == b['user_id'],
              orElse: () => {});
          return {...b, 'customer': p};
        }).toList();
      }

      if (mounted) {
        setState(() {
          _acceptedBookings = merged;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Schedule load error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markCompleted(Map<String, dynamic> booking) async {
    final bookingId = booking['id'];
    final salonId = widget.selectedShop['id'];

    double bookingRevenue = (booking['price'] as num?)?.toDouble() ?? 0.0;
    final addons = booking['addons'] as List<dynamic>? ?? [];
    for (var addon in addons) {
      if (addon['status'] == 'accepted') {
        bookingRevenue += (addon['price'] as num?)?.toDouble() ?? 0.0;
      }
    }

    try {
      await Supabase.instance.client
          .from('bookings')
          .update({'status': 'completed'}).eq('id', bookingId);

      final shopData = await Supabase.instance.client
          .from('barber_shops')
          .select('total_bookings, total_earnings')
          .eq('id', salonId)
          .single();

      int currentBookings = (shopData['total_bookings'] as num?)?.toInt() ?? 0;
      double currentEarnings =
          (shopData['total_earnings'] as num?)?.toDouble() ?? 0.0;

      await Supabase.instance.client.from('barber_shops').update({
        'total_bookings': currentBookings + 1,
        'total_earnings': currentEarnings + bookingRevenue,
      }).eq('id', salonId);

      _fetchAcceptedBookings();
    } catch (e) {
      debugPrint("Error marking completed and updating revenue: $e");
    }
  }

  Future<void> _cancelBooking(int id) async {
    await Supabase.instance.client
        .from('bookings')
        .update({'status': 'rejected'}).eq('id', id);
    _fetchAcceptedBookings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Upcoming Appointments",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            Text(
              widget.selectedShop['name'] ?? '',
              style: GoogleFonts.poppins(fontSize: 13, color: textGray),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: accentOrange),
            onPressed: _fetchAcceptedBookings,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: SpinKitPulsingGrid(color: accentOrange, size: 50.0))
          : _acceptedBookings.isEmpty
              ? _buildEmptyState(
                  "No upcoming appointments", Icons.event_available_rounded)
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _acceptedBookings.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final b = _acceptedBookings[index];
                    final customer = b['customer'] ?? {};
                    final dt = DateTime.parse(b['booking_date']).toLocal();
                    final paymentStatus = b['payment_status'] ?? 'pending';

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  customer['full_name'] ?? 'Client',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: textDark,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                DateFormat('d MMM • h:mm a').format(dt),
                                style: GoogleFonts.poppins(
                                  color: accentOrange,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            b['service_name'] ?? 'Service',
                            style: GoogleFonts.poppins(
                                color: textGray, fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                paymentStatus == 'paid'
                                    ? Icons.check_circle_rounded
                                    : Icons.pending_actions_rounded,
                                size: 16,
                                color: paymentStatus == 'paid'
                                    ? Colors.green
                                    : Colors.orange,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                paymentStatus == 'paid'
                                    ? "Paid Online"
                                    : "Pay at Salon",
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: paymentStatus == 'paid'
                                      ? Colors.green
                                      : Colors.orange,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => _cancelBooking(b['id']),
                                style: TextButton.styleFrom(
                                    foregroundColor: Colors.red.shade700),
                                child: const Text("Cancel"),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () => _markCompleted(b),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accentOrange,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text("Mark Complete"),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: textGray.withValues(alpha: 0.4)),
          const SizedBox(height: 16),
          Text(message,
              style: GoogleFonts.poppins(fontSize: 16, color: textGray)),
        ],
      ),
    );
  }
}

class _MyShopTab extends StatefulWidget {
  final Map<String, dynamic> selectedShop;
  final VoidCallback? onRefresh;
  const _MyShopTab({required this.selectedShop, this.onRefresh});

  @override
  State<_MyShopTab> createState() => _MyShopTabState();
}

class _MyShopTabState extends State<_MyShopTab> {
  bool _isLoading = true;
  int _totalBookings = 0;
  double _totalRevenue = 0.0;
  double? _liveRating;

  @override
  void initState() {
    super.initState();
    _liveRating = (widget.selectedShop['rating'] as num?)?.toDouble();
    _fetchShopStats();
  }

  @override
  void didUpdateWidget(covariant _MyShopTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedShop['id'] != widget.selectedShop['id']) {
      _liveRating = (widget.selectedShop['rating'] as num?)?.toDouble();
      _fetchShopStats();
    }
  }

  Future<void> _fetchShopStats() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final shopId = widget.selectedShop['id'];

      final shopData = await Supabase.instance.client
          .from('barber_shops')
          .select('rating')
          .eq('id', shopId)
          .maybeSingle();

      double? updatedRating = _liveRating;
      if (shopData != null && shopData['rating'] != null) {
        updatedRating = double.tryParse(shopData['rating'].toString());
      }

      final res = await Supabase.instance.client
          .from('bookings')
          .select('price, status, addons')
          .eq('salon_id', shopId)
          .neq('status', 'rejected');

      final list = List<dynamic>.from(res);
      int count = list.length;
      double revenue = 0.0;

      for (var b in list) {
        if (b['status'] == 'completed') {
          revenue += (b['price'] as num?)?.toDouble() ?? 0;
          final addons = b['addons'] as List<dynamic>? ?? [];
          for (var addon in addons) {
            if (addon['status'] == 'accepted') {
              revenue += (addon['price'] as num?)?.toDouble() ?? 0;
            }
          }
        }
      }

      if (mounted) {
        setState(() {
          _totalBookings = count;
          _totalRevenue = revenue;
          _liveRating = updatedRating;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Stats error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openServiceManager(BuildContext context, int shopId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ManageServicesSheet(shopId: shopId),
    );
  }

  void _openStaffManager(BuildContext context, int shopId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ManageStaffSheet(shopId: shopId),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: SpinKitPulsingGrid(color: accentOrange, size: 50.0));
    }

    final shop = widget.selectedShop;
    final imageUrl = (shop['image_urls'] as List<dynamic>?)?.isNotEmpty == true
        ? shop['image_urls'][0] as String
        : '';

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: Text(
          "My Salon",
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: textDark,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: accentOrange),
            onPressed: _fetchShopStats,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: borderLight,
                      image: imageUrl.isNotEmpty
                          ? DecorationImage(
                              image: NetworkImage(imageUrl), fit: BoxFit.cover)
                          : null,
                    ),
                    child: imageUrl.isEmpty
                        ? Icon(Icons.storefront_rounded,
                            size: 40, color: textGray.withValues(alpha: 0.6))
                        : null,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop['name'] ?? 'Your Salon',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: textDark,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          shop['address'] ?? 'Location not set',
                          style: GoogleFonts.poppins(
                              fontSize: 14, color: textGray),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 16, color: Colors.amber),
                            const SizedBox(width: 4),
                            Text(
                              _liveRating != null
                                  ? _liveRating!.toStringAsFixed(1)
                                  : '—',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: "Total Bookings",
                    value: "$_totalBookings",
                    icon: Icons.calendar_today_rounded,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatCard(
                    title: "Revenue",
                    value: "₹${_totalRevenue.toStringAsFixed(0)}",
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              "Manage Salon",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.4,
              children: [
                _MenuCard(
                  icon: Icons.content_cut_rounded,
                  title: "Services",
                  color: Colors.blue,
                  onTap: () =>
                      _openServiceManager(context, widget.selectedShop['id']),
                ),
                _MenuCard(
                  icon: Icons.people_alt_rounded,
                  title: "Staff",
                  color: Colors.indigo,
                  onTap: () =>
                      _openStaffManager(context, widget.selectedShop['id']),
                ),
                _MenuCard(
                  icon: Icons.schedule_rounded,
                  title: "Hours",
                  color: accentOrange,
                  onTap: () async {
                    final current =
                        widget.selectedShop['opening_hours'] as String?;
                    final updated = await Navigator.push<String?>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OpeningHoursEditorPage(
                          shopId: widget.selectedShop['id'].toString(),
                          currentHours: current,
                        ),
                      ),
                    );

                    if (updated != null && mounted) {
                      _fetchShopStats();
                    }
                  },
                ),
                _MenuCard(
                  icon: Icons.edit_rounded,
                  title: "Edit Shop",
                  color: Colors.teal,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BarberShopDetailsPage(
                            shopId: widget.selectedShop['id']),
                      ),
                    ).then((_) => _fetchShopStats());
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              "Moderation Settings",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const OwnerModerationTrackerPage(),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.orange.shade50, Colors.orange.shade100.withValues(alpha: 0.5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.orange.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.shade200.withValues(alpha: 0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Colors.orange,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Flagged Reviews Tracker",
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Track reviews you flagged and their moderation status.",
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: textGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: textGray,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Marketing & Promotions",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PromotionPage(
                      salonId: int.parse(shop['id'].toString()),
                      salonName: shop['name']?.toString() ?? 'My Salon',
                    ),
                  ),
                ).then((_) {
                  if (mounted) {
                    _fetchShopStats();
                    widget.onRefresh?.call();
                  }
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.teal.shade50, Colors.teal.shade100.withValues(alpha: 0.5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.teal.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.teal.shade200.withValues(alpha: 0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Color(0xFF147D73),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.rocket_launch_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Promote Your Salon",
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            shop['promotion_tier'] != null && shop['promotion_tier'] != 'none'
                                ? "Active plan: ${shop['promotion_tier'].toString().toUpperCase()}"
                                : "Subscribe to promotion tiers and boost your search ranking.",
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: textGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: textGray,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [cardBg, bgLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderLight, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: textGray, size: 22),
          const SizedBox(height: 16),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.poppins(fontSize: 13, color: textGray),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _MenuCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderLight, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageServicesSheet extends StatefulWidget {
  final int shopId;
  const _ManageServicesSheet({required this.shopId});

  @override
  State<_ManageServicesSheet> createState() => _ManageServicesSheetState();
}

class _ManageServicesSheetState extends State<_ManageServicesSheet> {
  List<Map<String, dynamic>> _services = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final res = await Supabase.instance.client
        .from('services')
        .select()
        .eq('salon_id', widget.shopId);
    if (mounted) {
      setState(() {
        _services = List<Map<String, dynamic>>.from(res);
        _isLoading = false;
      });
    }
  }

  Future<void> _addService(String name, double price) async {
    await Supabase.instance.client.from('services').insert({
      'salon_id': widget.shopId,
      'name': name.trim(),
      'price': price,
    });
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Manage Services",
                style: GoogleFonts.poppins(
                    fontSize: 22, fontWeight: FontWeight.w700, color: textDark),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_rounded,
                    color: accentOrange, size: 32),
                onPressed: _showAddServiceDialog,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: borderLight),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: SpinKitPulsingGrid(color: accentOrange, size: 40.0))
                : _services.isEmpty
                    ? Center(
                        child: Text(
                          "No services added yet",
                          style: GoogleFonts.poppins(
                              color: textGray, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _services.length,
                        itemBuilder: (context, i) {
                          final s = _services[i];
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 8),
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accentOrange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.content_cut_rounded,
                                  color: accentOrange, size: 22),
                            ),
                            title: Text(
                              s['name'] ?? '—',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600),
                            ),
                            trailing: Text(
                              "₹${(s['price'] as num?)?.toStringAsFixed(0) ?? '—'}",
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                color: accentOrange,
                                fontSize: 16,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  void _showAddServiceDialog() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Add Service",
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: "Service Name",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Price (₹)",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel", style: TextStyle(color: textGray))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accentOrange,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final name = nameCtrl.text.trim();
              final priceStr = priceCtrl.text.trim();
              if (name.isEmpty || priceStr.isEmpty) return;
              final price = double.tryParse(priceStr) ?? 0;
              if (price <= 0) return;
              _addService(name, price);
              Navigator.pop(ctx);
            },
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _ManageStaffSheet extends StatefulWidget {
  final int shopId;
  const _ManageStaffSheet({required this.shopId});

  @override
  State<_ManageStaffSheet> createState() => _ManageStaffSheetState();
}

class _ManageStaffSheetState extends State<_ManageStaffSheet> {
  List<Map<String, dynamic>> _staff = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final res = await Supabase.instance.client
        .from('staff')
        .select()
        .eq('salon_id', widget.shopId);
    if (mounted) {
      setState(() {
        _staff = List<Map<String, dynamic>>.from(res);
        _isLoading = false;
      });
    }
  }

  Future<void> _addStaff(String name, String? specialty) async {
    await Supabase.instance.client.from('staff').insert({
      'salon_id': widget.shopId,
      'name': name.trim(),
      'specialty':
          specialty?.trim().isNotEmpty == true ? specialty!.trim() : null,
    });
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Manage Team",
                style: GoogleFonts.poppins(
                    fontSize: 22, fontWeight: FontWeight.w700, color: textDark),
              ),
              IconButton(
                icon: const Icon(Icons.person_add_rounded,
                    color: accentOrange, size: 32),
                onPressed: _showAddStaffDialog,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: borderLight),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: SpinKitPulsingGrid(color: accentOrange, size: 40.0))
                : _staff.isEmpty
                    ? Center(
                        child: Text(
                          "No staff members added",
                          style: GoogleFonts.poppins(
                              color: textGray, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _staff.length,
                        itemBuilder: (context, i) {
                          final member = _staff[i];
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 8),
                            leading: CircleAvatar(
                              radius: 26,
                              backgroundColor:
                                  accentOrange.withValues(alpha: 0.15),
                              child: Text(
                                (member['name'] as String?)
                                        ?.substring(0, 1)
                                        .toUpperCase() ??
                                    '?',
                                style: GoogleFonts.poppins(
                                  color: accentOrange,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(
                              member['name'] ?? '—',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600),
                            ),
                            subtitle: member['specialty'] != null
                                ? Text(
                                    member['specialty'],
                                    style: GoogleFonts.poppins(
                                        color: textGray, fontSize: 13),
                                  )
                                : null,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  void _showAddStaffDialog() {
    final nameCtrl = TextEditingController();
    final specialtyCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Add Team Member",
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: "Full Name",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: specialtyCtrl,
              decoration: InputDecoration(
                labelText: "Specialty (optional)",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel", style: TextStyle(color: textGray))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accentOrange,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              _addStaff(name, specialtyCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _BookingCard({
    required this.booking,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final customer = booking['customer'] ?? {};
    final name = customer['full_name'] ?? 'Guest';
    final phone = customer['phone'] ?? '—';
    final initials = name.isNotEmpty ? name[0].toUpperCase() : '?';

    final service = booking['service_name'] ?? 'Service';
    final price = (booking['price'] as num?)?.toDouble() ?? 0.0;
    final dt = DateTime.parse(booking['booking_date']).toLocal();
    final dateStr = DateFormat('d MMM • h:mm a').format(dt);
    final paymentStatus = booking['payment_status'] ?? 'pending';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderLight, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            decoration: BoxDecoration(
              color: accentOrange.withValues(alpha: 0.07),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.access_time_rounded,
                            size: 16, color: accentOrange),
                        const SizedBox(width: 6),
                        Text(
                          dateStr,
                          style: GoogleFonts.poppins(
                            color: accentOrange,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  "₹${price.toStringAsFixed(0)}",
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: accentOrange,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: textDark,
                      child: Text(
                        initials,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: textDark,
                            ),
                          ),
                          Text(
                            phone,
                            style: GoogleFonts.poppins(
                                fontSize: 13, color: textGray),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      paymentStatus == 'paid'
                          ? Icons.check_circle_rounded
                          : Icons.pending_actions_rounded,
                      size: 16,
                      color: paymentStatus == 'paid'
                          ? Colors.green
                          : Colors.orange,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      paymentStatus == 'paid' ? "Paid Online" : "Pay at Salon",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: paymentStatus == 'paid'
                            ? Colors.green
                            : Colors.orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onReject,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.red.shade300),
                          foregroundColor: Colors.red.shade700,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text("Decline",
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onAccept,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentOrange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text("Accept",
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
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
