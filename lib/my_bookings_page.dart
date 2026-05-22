import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

const Color primaryTeal = Color(0xFF147D73);
const Color accentOrange = Color(0xFFF59E0B);
const Color bgLight = Color(0xFFF8FAFC);
const Color textDark = Color(0xFF1E293B);
const Color textGray = Color(0xFF64748B);

class MyBookingsPage extends StatefulWidget {
  const MyBookingsPage({super.key});

  @override
  State<MyBookingsPage> createState() => _MyBookingsPageState();
}

class _MyBookingsPageState extends State<MyBookingsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          "My Bookings",
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: textDark,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: primaryTeal,
          labelColor: primaryTeal,
          unselectedLabelColor: textGray,
          labelStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: const [
            Tab(text: "Upcoming"),
            Tab(text: "History"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          BookingList(statusFilter: "upcoming"),
          BookingList(statusFilter: "history"),
        ],
      ),
    );
  }
}

class BookingList extends StatefulWidget {
  final String statusFilter;

  const BookingList({super.key, required this.statusFilter});

  @override
  State<BookingList> createState() => _BookingListState();
}

class _BookingListState extends State<BookingList> {
  late Future<List<Map<String, dynamic>>> _bookingsFuture;
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _bookingsFuture = _fetchBookings();
    _setupRealtime();
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  void _setupRealtime() {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    _realtimeChannel = Supabase.instance.client
        .channel('public:bookings_user_${widget.statusFilter}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            _refreshList();
          },
        )
        .subscribe();
  }

  void _refreshList() {
    if (mounted) {
      setState(() {
        _bookingsFuture = _fetchBookings();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _fetchBookings() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) return [];

    try {
      List<String> statuses;
      if (widget.statusFilter == "upcoming") {
        statuses = ['pending', 'accepted'];
      } else {
        statuses = ['completed', 'rejected'];
      }

      final response = await Supabase.instance.client
          .from('bookings')
          .select('*, barber_shops(name, image_urls, owner_id, address)')
          .eq('user_id', userId)
          .filter('status', 'in', statuses)
          .order('booking_date', ascending: widget.statusFilter == 'upcoming');

      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching bookings: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _bookingsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: primaryTeal));
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading bookings',
              style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 16),
            ),
          );
        }

        final bookings = snapshot.data ?? [];

        if (bookings.isEmpty) {
          return _buildEmptyState();
        }

        return RefreshIndicator(
          color: primaryTeal,
          onRefresh: () async => _refreshList(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final booking = bookings[index];
              return BookingCard(
                booking: booking,
                onUpdate: _refreshList,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            widget.statusFilter == "upcoming"
                ? Icons.event_busy_outlined
                : Icons.history,
            size: 90,
            color: textGray.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 20),
          Text(
            widget.statusFilter == "upcoming"
                ? "No upcoming bookings"
                : "No past bookings yet",
            style: GoogleFonts.poppins(
              fontSize: 20,
              color: textGray,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.statusFilter == "upcoming"
                ? "Your upcoming appointments will appear here"
                : "Completed or cancelled bookings will show here",
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: textGray.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class BookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final VoidCallback onUpdate;

  const BookingCard({
    super.key,
    required this.booking,
    required this.onUpdate,
  });

  Future<void> _generateAndDownloadInvoice(BuildContext context) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Downloading Invoice..."),
            backgroundColor: primaryTeal,
            duration: Duration(seconds: 1)),
      );

      final doc = pw.Document();

      final shopData = booking['barber_shops'] as Map<String, dynamic>? ?? {};
      final shopName = shopData['name'] ?? 'Barber Shop';
      final shopAddress = shopData['address'] ?? 'Local Barber';
      final serviceName = booking['service_name'] ?? 'Service';
      final basePrice = (booking['price'] as num?)?.toDouble() ?? 0.0;
      final bookingId = booking['id']?.toString() ?? '000';

      final DateTime dateTime =
          DateTime.parse(booking["booking_date"]).toLocal();
      final String formattedDate =
          DateFormat('MMMM d, yyyy - h:mm a').format(dateTime);

      final List<dynamic> rawAddons =
          booking['addons'] != null ? List.from(booking['addons']) : [];
      final acceptedAddons =
          rawAddons.where((a) => a['status'] == 'accepted').toList();

      double addonsTotal = 0;
      for (var a in acceptedAddons) {
        addonsTotal += (a['price'] as num?)?.toDouble() ?? 0.0;
      }

      final double grandTotal = basePrice + addonsTotal;
      final double taxableValue = grandTotal / 1.18;
      final double gstAmount = grandTotal - taxableValue;

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(shopName,
                            style: pw.TextStyle(
                                fontSize: 24, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 4),
                        pw.Text(shopAddress,
                            style: const pw.TextStyle(
                                fontSize: 12, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text("TAX INVOICE",
                            style: pw.TextStyle(
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.teal)),
                        pw.SizedBox(height: 4),
                        pw.Text("Invoice #: INV-$bookingId"),
                        pw.Text(
                            "Date: ${DateFormat('dd MMM yyyy').format(DateTime.now())}"),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 40),
                pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
                    ),
                    child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text("Appointment Date & Time:",
                                    style: pw.TextStyle(
                                        fontWeight: pw.FontWeight.bold)),
                                pw.SizedBox(height: 4),
                                pw.Text(formattedDate),
                              ]),
                          pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text("Payment Status:",
                                    style: pw.TextStyle(
                                        fontWeight: pw.FontWeight.bold)),
                                pw.SizedBox(height: 4),
                                pw.Text(
                                    (booking['payment_status'] ?? 'Pending')
                                        .toString()
                                        .toUpperCase(),
                                    style: pw.TextStyle(
                                        color:
                                            booking['payment_status'] == 'paid'
                                                ? PdfColors.green
                                                : PdfColors.orange)),
                              ]),
                        ])),
                pw.SizedBox(height: 30),
                pw.Table.fromTextArray(
                  context: context,
                  border: null,
                  headerStyle: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  headerDecoration:
                      const pw.BoxDecoration(color: PdfColors.teal),
                  cellHeight: 30,
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerRight,
                  },
                  data: [
                    ['Description', 'Amount (INR)'],
                    [serviceName, basePrice.toStringAsFixed(2)],
                    ...acceptedAddons.map((addon) => [
                          'Add-on: ${addon['name']}',
                          (addon['price'] as num).toDouble().toStringAsFixed(2)
                        ]),
                  ],
                ),
                pw.Divider(color: PdfColors.grey400),
                pw.SizedBox(height: 10),
                pw.Container(
                    alignment: pw.Alignment.centerRight,
                    child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.end,
                        children: [
                          pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text("Taxable Value:"),
                                pw.Text("GST (18%):"),
                                pw.SizedBox(height: 8),
                                pw.Text("GRAND TOTAL:",
                                    style: pw.TextStyle(
                                        fontWeight: pw.FontWeight.bold,
                                        fontSize: 16)),
                              ]),
                          pw.SizedBox(width: 30),
                          pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text(taxableValue.toStringAsFixed(2)),
                                pw.Text(gstAmount.toStringAsFixed(2)),
                                pw.SizedBox(height: 8),
                                pw.Text(grandTotal.toStringAsFixed(2),
                                    style: pw.TextStyle(
                                        fontWeight: pw.FontWeight.bold,
                                        fontSize: 16)),
                              ]),
                        ])),
                pw.Spacer(),
                pw.Center(
                    child: pw.Text(
                  "Thank you for choosing $shopName!",
                  style: const pw.TextStyle(color: PdfColors.grey600),
                ))
              ],
            );
          },
        ),
      );

      final bytes = await doc.save();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/Invoice_INV-$bookingId.pdf');

      await file.writeAsBytes(bytes);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Invoice saved successfully!"),
              backgroundColor: Colors.green),
        );
      }

      final result = await OpenFile.open(file.path);

      if (result.type != ResultType.done && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  "File saved, but no PDF viewer found on your phone to open it."),
              backgroundColor: accentOrange),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Failed to download: $e"),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showAddServiceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: _AddServiceBottomSheet(
            salonId: booking['salon_id'],
            bookingId: booking['id'],
            onSuccess: onUpdate,
          ),
        ),
      ),
    );
  }

  Future<void> _cancelBooking(BuildContext context) async {
    try {
      await Supabase.instance.client
          .from('bookings')
          .update({'status': 'rejected'}).eq('id', booking['id']);

      final shopData = booking['barber_shops'] as Map<String, dynamic>? ?? {};
      final ownerId = shopData['owner_id'];

      if (ownerId != null) {
        await Supabase.instance.client.from('inbox_messages').insert({
          'user_id': ownerId,
          'salon_id': booking['salon_id'],
          'booking_id': booking['id'],
          'title': 'Booking Cancelled',
          'message': 'A customer has cancelled their booking.',
          'type': 'booking_cancelled',
          'is_read': false,
        });
      }

      onUpdate();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Booking cancelled")));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  void _showCancelDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Cancel Booking?"),
        content: const Text("Are you sure you want to cancel this booking?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("No")),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _cancelBooking(context);
            },
            child:
                const Text("Yes, Cancel", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _rescheduleBooking(
      BuildContext context, DateTime newDate, String reason) async {
    try {
      await Supabase.instance.client.from('bookings').update({
        'reschedule_requested': true,
        'reschedule_date': newDate.toIso8601String(),
        'reschedule_reason': reason,
      }).eq('id', booking['id']);

      final shopData = booking['barber_shops'] as Map<String, dynamic>? ?? {};
      final ownerId = shopData['owner_id'];

      if (ownerId != null) {
        await Supabase.instance.client.from('inbox_messages').insert({
          'user_id': ownerId,
          'salon_id': booking['salon_id'],
          'booking_id': booking['id'],
          'title': 'Reschedule Request',
          'message': 'A customer requested to reschedule.',
          'type': 'reschedule_request',
          'is_read': false,
        });
      }

      onUpdate();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Reschedule request sent")));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  void _showRescheduleDialog(BuildContext context) {
    DateTime selectedDateTime = DateTime.now().add(const Duration(days: 1));
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            title: const Text("Request Reschedule"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(DateFormat('MMM dd, yyyy - HH:mm')
                        .format(selectedDateTime)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: dialogCtx,
                        initialDate: selectedDateTime,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (date != null && dialogCtx.mounted) {
                        final time = await showTimePicker(
                          context: dialogCtx,
                          initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                        );
                        if (time != null) {
                          setDialogState(() {
                            selectedDateTime = DateTime(date.year, date.month,
                                date.day, time.hour, time.minute);
                          });
                        }
                      }
                    },
                  ),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                        labelText: "Reason for rescheduling"),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cancel")),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _rescheduleBooking(
                      context, selectedDateTime, reasonCtrl.text);
                },
                child: const Text("Send Request"),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = booking['status'] as String;
    final paymentStatus = booking['payment_status'] ?? 'pending';

    final isRejected = status == "rejected";
    final isCompleted = status == "completed";
    final isAccepted = status == "accepted";

    final bool canDownloadInvoice = (paymentStatus == 'paid' || isCompleted);

    Color statusColor;
    Color statusBgColor;
    String statusText = status.toUpperCase();

    if (isRejected) {
      statusColor = Colors.red.shade700;
      statusBgColor = Colors.red.shade50;
    } else if (isCompleted) {
      statusColor = textGray;
      statusBgColor = textGray.withValues(alpha: 0.12);
    } else if (isAccepted) {
      statusColor = primaryTeal;
      statusBgColor = primaryTeal.withValues(alpha: 0.12);
      statusText = "ACCEPTED";
    } else {
      statusColor = accentOrange;
      statusBgColor = accentOrange.withValues(alpha: 0.12);
      statusText = "PENDING";
    }

    final DateTime dateTime = DateTime.parse(booking["booking_date"]).toLocal();
    final String formattedDate = DateFormat('EEE, MMM d').format(dateTime);
    final String formattedTime = DateFormat('h:mm a').format(dateTime);

    final String? endTimeStr = booking['end_time'];
    String endTimeFormatted = "";
    if (endTimeStr != null) {
      final endDateTime = DateTime.parse(endTimeStr).toLocal();
      endTimeFormatted = DateFormat('h:mm a').format(endDateTime);
    }

    final shopData = booking['barber_shops'] as Map<String, dynamic>? ?? {};
    final shopName = shopData['name'] ?? 'Unknown Shop';

    String shopImage = '';
    if (shopData['image_urls'] != null) {
      final List images = shopData['image_urls'] as List;
      if (images.isNotEmpty) {
        shopImage = images[0].toString();
      }
    }

    final List<dynamic> addons =
        booking['addons'] != null ? List.from(booking['addons']) : [];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  shopImage,
                  width: 70,
                  height: 70,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 70,
                    height: 70,
                    color: Colors.grey[100],
                    child: const Icon(Icons.store, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking["service_name"] ?? "Service",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: textGray,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_today,
                                size: 16, color: primaryTeal),
                            const SizedBox(width: 6),
                            Text(
                              formattedDate,
                              style: GoogleFonts.poppins(
                                  color: textDark,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time,
                                size: 16, color: primaryTeal),
                            const SizedBox(width: 6),
                            Text(
                              endTimeFormatted.isNotEmpty
                                  ? "$formattedTime - $endTimeFormatted"
                                  : formattedTime,
                              style: GoogleFonts.poppins(
                                  color: textDark,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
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
                color: paymentStatus == 'paid' ? Colors.green : Colors.orange,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  paymentStatus == 'paid' ? "Paid Online" : "Pay at Salon",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color:
                        paymentStatus == 'paid' ? Colors.green : Colors.orange,
                  ),
                ),
              ),
            ],
          ),
          if (addons.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              "Requested Add-ons:",
              style: GoogleFonts.poppins(
                  fontSize: 13, fontWeight: FontWeight.w600, color: textGray),
            ),
            const SizedBox(height: 8),
            ...addons.map((addon) {
              final status = addon['status'];
              Color color = accentOrange;
              IconData icon = Icons.access_time;
              TextDecoration decoration = TextDecoration.none;

              if (status == 'accepted') {
                color = primaryTeal;
                icon = Icons.check_circle;
              } else if (status == 'rejected') {
                color = Colors.red.shade700;
                icon = Icons.cancel;
                decoration = TextDecoration.lineThrough;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "${addon['name']} (+₹${addon['price']})",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 14,
                            decoration: decoration,
                            color: textDark),
                      ),
                    ),
                    Text(
                      status.toString().toUpperCase(),
                      style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: color),
                    )
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                "₹${(booking["price"] as num).toStringAsFixed(0)}",
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textDark,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canDownloadInvoice)
                      InkWell(
                        onTap: () => _generateAndDownloadInvoice(context),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Colors.blue.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.receipt_long,
                                  size: 16, color: Colors.blue),
                              const SizedBox(width: 4),
                              Text(
                                "Invoice",
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blue),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (status == "pending" || status == "accepted")
                      InkWell(
                        onTap: () => _showAddServiceSheet(context),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: primaryTeal.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: primaryTeal.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add,
                                  size: 16, color: primaryTeal),
                              const SizedBox(width: 4),
                              Text(
                                "Add Service",
                                style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: primaryTeal),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: statusBgColor,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        statusText,
                        style: GoogleFonts.poppins(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (status == "pending" || status == "accepted") ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _showCancelDialog(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade200),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text("Cancel",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600, fontSize: 14)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _showRescheduleDialog(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryTeal.withValues(alpha: 0.1),
                      foregroundColor: primaryTeal,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text("Reschedule",
                        style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600, fontSize: 14)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AddServiceBottomSheet extends StatefulWidget {
  final int salonId;
  final int bookingId;
  final VoidCallback onSuccess;

  const _AddServiceBottomSheet({
    required this.salonId,
    required this.bookingId,
    required this.onSuccess,
  });

  @override
  State<_AddServiceBottomSheet> createState() => _AddServiceBottomSheetState();
}

class _AddServiceBottomSheetState extends State<_AddServiceBottomSheet> {
  List<Map<String, dynamic>> _services = [];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _fetchServices();
  }

  Future<void> _fetchServices() async {
    try {
      final response = await Supabase.instance.client
          .from('services')
          .select()
          .eq('salon_id', widget.salonId);

      if (mounted) {
        setState(() {
          _services = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addServiceToBooking(Map<String, dynamic> service) async {
    setState(() => _isSaving = true);

    try {
      final res = await Supabase.instance.client
          .from('bookings')
          .select('addons')
          .eq('id', widget.bookingId)
          .single();

      List<dynamic> currentAddons = [];
      if (res['addons'] != null && res['addons'] is List) {
        currentAddons = List.from(res['addons']);
      }

      final Map<String, dynamic> addonData = {
        "name": service['name'],
        "price": service['price'],
        "status": "pending"
      };

      currentAddons.add(addonData);

      await Supabase.instance.client
          .from('bookings')
          .update({'addons': currentAddons}).eq('id', widget.bookingId);

      if (mounted) {
        Navigator.pop(context);
        widget.onSuccess();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Add-on Requested!"),
            backgroundColor: primaryTeal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final height = size.height;

    return Container(
      height: (height * 0.6).clamp(400.0, 800.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 50,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 20),
          Text("Add Service",
              style: GoogleFonts.poppins(
                  fontSize: 22, fontWeight: FontWeight.w700, color: textDark)),
          const SizedBox(height: 4),
          Text("Select a service to add to this booking",
              style: GoogleFonts.poppins(color: textGray, fontSize: 15)),
          const SizedBox(height: 20),
          if (_isSaving)
            const Expanded(
                child: Center(
                    child: CircularProgressIndicator(color: primaryTeal)))
          else if (_isLoading)
            const Expanded(
                child: Center(
                    child: CircularProgressIndicator(color: primaryTeal)))
          else if (_services.isEmpty)
            const Expanded(
                child: Center(child: Text("No extra services available")))
          else
            Expanded(
              child: ListView.separated(
                itemCount: _services.length,
                separatorBuilder: (c, i) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final service = _services[index];
                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey[200]!),
                    ),
                    title: Text(
                      service['name'],
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: textDark),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("₹${service['price']}",
                            style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: primaryTeal)),
                        const SizedBox(width: 12),
                        const Icon(Icons.add_circle_outline,
                            color: primaryTeal, size: 28),
                      ],
                    ),
                    onTap: () => _addServiceToBooking(service),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
