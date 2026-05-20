import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

const Color primaryTeal = Color(0xFF147D73);
const Color accentOrange = Color(0xFFF59E0B);
const Color bgLight = Color(0xFFF8FAFC);
const Color textDark = Color(0xFF1E293B);
const Color textGray = Color(0xFF64748B);

class SalonReviewsPage extends StatefulWidget {
  final int salonId;
  final String salonName;

  const SalonReviewsPage({
    super.key,
    required this.salonId,
    required this.salonName,
  });

  @override
  State<SalonReviewsPage> createState() => _SalonReviewsPageState();
}

class _SalonReviewsPageState extends State<SalonReviewsPage> {
  List<Map<String, dynamic>> _reviews = [];
  bool _isLoading = true;
  double _averageRating = 0.0;

  @override
  void initState() {
    super.initState();
    _fetchReviews();
  }

  Future<void> _fetchReviews() async {
    try {
      final response = await Supabase.instance.client
          .from('reviews')
          .select('*, profiles(full_name)')
          .eq('salon_id', widget.salonId)
          .order('created_at', ascending: false);

      final data = List<Map<String, dynamic>>.from(response);

      double total = 0;
      if (data.isNotEmpty) {
        for (var r in data) {
          total += (r['rating'] as num).toDouble();
        }
        _averageRating = total / data.length;
      }

      if (mounted) {
        setState(() {
          _reviews = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching reviews: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAddReviewSheet() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please login to write a review")),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddReviewSheet(
        salonId: widget.salonId,
        onReviewAdded: _fetchReviews,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Reviews",
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryTeal))
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _averageRating.toStringAsFixed(1),
                        style: GoogleFonts.poppins(
                          fontSize: 48,
                          fontWeight: FontWeight.w700,
                          color: primaryTeal,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: List.generate(5, (index) {
                              return Icon(
                                index < _averageRating.round()
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: accentOrange,
                                size: 24,
                              );
                            }),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Based on ${_reviews.length} reviews",
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: textGray,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _reviews.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.rate_review_outlined,
                                size: 90,
                                color: textGray.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                "No reviews yet",
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  color: textGray,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "Be the first to share your experience!",
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: textGray.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _reviews.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final review = _reviews[index];
                            final profile = review['profiles'] ?? {};
                            final name = profile['full_name'] ?? 'Anonymous';
                            final date = DateTime.parse(review['created_at']);
                            final rating = review['rating'] as num;

                            return Container(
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
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor:
                                            primaryTeal.withValues(alpha: 0.12),
                                        child: Text(
                                          name[0].toUpperCase(),
                                          style: GoogleFonts.poppins(
                                            color: primaryTeal,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: GoogleFonts.poppins(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                                color: textDark,
                                              ),
                                            ),
                                            Text(
                                              DateFormat('MMM d, yyyy')
                                                  .format(date),
                                              style: GoogleFonts.poppins(
                                                fontSize: 13,
                                                color: textGray,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: accentOrange.withValues(
                                              alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              rating.toStringAsFixed(1),
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: accentOrange,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Icon(Icons.star_rounded,
                                                color: accentOrange, size: 18),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (review['comment'] != null &&
                                      review['comment']
                                          .toString()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      review['comment'].toString(),
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        height: 1.5,
                                        color: textDark,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddReviewSheet,
        backgroundColor: primaryTeal,
        child: const Icon(Icons.rate_review_rounded, color: Colors.white),
      ),
    );
  }
}

class _AddReviewSheet extends StatefulWidget {
  final int salonId;
  final VoidCallback onReviewAdded;

  const _AddReviewSheet({
    required this.salonId,
    required this.onReviewAdded,
  });

  @override
  State<_AddReviewSheet> createState() => _AddReviewSheetState();
}

class _AddReviewSheetState extends State<_AddReviewSheet> {
  int _selectedRating = 0;
  final TextEditingController _commentCtrl = TextEditingController();
  bool _isSubmitting = false;

  Future<void> _submitReview() async {
    if (_selectedRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a star rating")),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final user = Supabase.instance.client.auth.currentUser!;

    try {
      await Supabase.instance.client.from('reviews').insert({
        'salon_id': widget.salonId,
        'user_id': user.id,
        'rating': _selectedRating,
        'comment': _commentCtrl.text.trim(),
      });

      if (mounted) {
        Navigator.pop(context);
        widget.onReviewAdded();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("Review submitted!"),
            backgroundColor: primaryTeal,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        if (e.toString().contains("unique_user_salon_review")) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text("You have already reviewed this salon.")),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e")),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final width = size.width;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                "Rate your experience",
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  return IconButton(
                    onPressed: () =>
                        setState(() => _selectedRating = index + 1),
                    icon: Icon(
                      index < _selectedRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: accentOrange,
                      size: 40,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _commentCtrl,
                maxLines: 4,
                style: GoogleFonts.poppins(fontSize: 15, color: textDark),
                decoration: InputDecoration(
                  hintText: "Share your experience (optional)",
                  hintStyle: GoogleFonts.poppins(color: textGray, fontSize: 15),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitReview,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryTeal,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          "Submit Review",
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
