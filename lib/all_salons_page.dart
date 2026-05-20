import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'salon_details_page.dart';
import 'salon_repository.dart';

class AllSalonsPage extends StatefulWidget {
  const AllSalonsPage({super.key});

  @override
  State<AllSalonsPage> createState() => _AllSalonsPageState();
}

class _AllSalonsPageState extends State<AllSalonsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  late Future<List<Map<String, dynamic>>> _salonsFuture;

  static const Color primaryTeal = Color(0xFF147D73);
  static const Color accentOrange = Color(0xFFF59E0B);
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textGray = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _salonsFuture = _fetchSalons('');
    _searchCtrl.addListener(() {
      setState(() {
        _salonsFuture = _fetchSalons(_searchCtrl.text);
      });
    });
  }

  Future<List<Map<String, dynamic>>> _fetchSalons(String query) async {
    if (query.trim().isEmpty) {
      return SalonRepository.instance.fetchSalons(search: '');
    }
    return SalonRepository.instance.searchSalons(search: query.trim());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: textDark, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "All Salons",
          style: GoogleFonts.poppins(
            color: textDark,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search salons...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _salonsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !_searchCtrl.text.isNotEmpty) {
                  return const Center(
                      child:
                          SpinKitPulsingGrid(color: primaryTeal, size: 50.0));
                }

                if (snapshot.hasError) {
                  return Center(child: Text("Error: ${snapshot.error}"));
                }

                final salons = snapshot.data ?? [];

                if (salons.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.storefront_outlined,
                            size: 64, color: textGray.withValues(alpha: 0.5)),
                        const SizedBox(height: 16),
                        Text(
                          "No salons found.",
                          style: GoogleFonts.poppins(
                              color: textGray, fontSize: 16),
                        ),
                      ],
                    ),
                  );
                }

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: salons.length,
                      separatorBuilder: (ctx, i) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final salon = salons[index];

                        String displayImage = '';
                        if (salon['image_urls'] != null) {
                          final List images = salon['image_urls'] as List;
                          if (images.isNotEmpty) {
                            displayImage = images[0].toString();
                          }
                        }

                        return _ModernSalonCard(
                          salon: salon,
                          imageUrl: displayImage,
                        );
                      },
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
}

class _ModernSalonCard extends StatelessWidget {
  final Map<String, dynamic> salon;
  final String imageUrl;

  const _ModernSalonCard({
    required this.salon,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final isOpen = salon['is_open'] == true;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (context) => SalonDetailsPage(salon: salon)),
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.grey.shade100, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 8),
            )
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  Image.network(
                    imageUrl,
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 100,
                      height: 100,
                      color: const Color(0xFFF1F5F9),
                      child: const Icon(Icons.image_not_supported_outlined,
                          color: Colors.grey),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text(
                        "Popular",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon['name'] ?? 'Unknown Salon',
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star,
                          color: Color(0xFFF59E0B), size: 16),
                      const SizedBox(width: 4),
                      Builder(builder: (context) {
                        final reviews = salon['reviews'];
                        int reviewCount = 0;
                        double rating =
                            (salon['rating'] as num?)?.toDouble() ?? 0.0;
                        if (reviews is List && reviews.isNotEmpty) {
                          reviewCount = reviews.length;
                          double total = 0;
                          for (final r in reviews) {
                            total += (r['rating'] as num?)?.toDouble() ?? 0.0;
                          }
                          rating = total / reviewCount;
                        }
                        return Row(
                          children: [
                            Text(
                              rating.toStringAsFixed(1),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            Text(
                              reviewCount > 0
                                  ? ' ($reviewCount reviews)'
                                  : ' (No reviews)',
                              style: const TextStyle(
                                  color: Color(0xFF64748B), fontSize: 12),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          color: Color(0xFF64748B), size: 14),
                      const SizedBox(width: 4),
                      const Text("Nearby",
                          style: TextStyle(
                              color: Color(0xFF64748B), fontSize: 12)),
                      const Spacer(),
                      Text(
                        isOpen ? "Open Now" : "Closed",
                        style: GoogleFonts.poppins(
                          color: isOpen ? const Color(0xFF22C55E) : Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: isOpen
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF147D73), Color(0xFF0F5E56)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF147D73)
                                      .withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                )
                              ],
                            ),
                            child: const Text(
                              "Book",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5),
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              "Closed",
                              style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5),
                            ),
                          ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
