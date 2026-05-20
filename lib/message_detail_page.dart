import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

const Color primaryTeal = Color(0xFF147D73);
const Color accentOrange = Color(0xFFF59E0B);
const Color bgLight = Color(0xFFF8FAFC);
const Color textDark = Color(0xFF1E293B);
const Color textGray = Color(0xFF64748B);

class MessageDetailPage extends StatefulWidget {
  final int messageId;
  final int? bookingId;
  final String title;
  final String salon;
  final String message;
  final String time;
  final String? type;
  final bool isRead;

  const MessageDetailPage({
    super.key,
    required this.messageId,
    this.bookingId,
    required this.title,
    required this.salon,
    required this.message,
    required this.time,
    this.type,
    this.isRead = true,
  });

  @override
  State<MessageDetailPage> createState() => _MessageDetailPageState();
}

class _MessageDetailPageState extends State<MessageDetailPage> {
  bool _isProcessing = false;

  Future<void> _acceptReschedule() async {
    if (widget.bookingId == null) return;

    setState(() => _isProcessing = true);
    try {
      final bookingRes = await Supabase.instance.client
          .from('bookings')
          .select('reschedule_date, salon_id, user_id')
          .eq('id', widget.bookingId!)
          .single();

      final String newDate = bookingRes['reschedule_date'];

      await Supabase.instance.client.from('bookings').update({
        'booking_date': newDate,
        'status': 'accepted',
        'reschedule_requested': false,
      }).eq('id', widget.bookingId!);

      final currentUserId = Supabase.instance.client.auth.currentUser?.id;
      final isCustomer = currentUserId == bookingRes['user_id'];

      String targetId = '';
      if (isCustomer) {
        final salonRes = await Supabase.instance.client
            .from('barber_shops')
            .select('owner_id')
            .eq('id', bookingRes['salon_id'])
            .single();
        targetId = salonRes['owner_id'];
      } else {
        targetId = bookingRes['user_id'];
      }

      await Supabase.instance.client.from('inbox_messages').insert({
        'user_id': targetId,
        'salon_id': bookingRes['salon_id'],
        'booking_id': widget.bookingId,
        'title': 'Reschedule Accepted',
        'message': 'The reschedule request for the booking has been accepted.',
        'type': 'reschedule_accepted',
        'is_read': false,
      });

      try {
        await Supabase.instance.client.functions
            .invoke('send-push-notification', body: {
          'user_id': targetId,
          'title': 'Reschedule Accepted',
          'body':
              'Your reschedule request is approved. New time: ${DateFormat('MMM dd, hh:mm a').format(DateTime.parse(newDate))}',
          'type': 'reschedule_accepted',
          'booking_id': widget.bookingId,
        });
      } catch (e) {
        debugPrint("Push notification error: $e");
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("Reschedule accepted"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Message",
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: primaryTeal.withValues(alpha: 0.12),
                          child: Icon(
                            Icons.notifications_active_rounded,
                            color: primaryTeal,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "From: ${widget.salon}",
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  color: primaryTeal,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          widget.time,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: textGray,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        widget.message,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          height: 1.6,
                          color: textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.type == 'reschedule_request')
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : _acceptReschedule,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryTeal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            "Accept Reschedule",
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
