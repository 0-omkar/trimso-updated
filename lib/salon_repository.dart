// lib/salon_repository.dart
//
// Single source of truth for all salon/barber-shop data access.
//
// ─── Design decisions ───────────────────────────────────────────────────────
//  • ONE canonical table: `barber_shops`.  Any legacy `salons` table
//    references should be removed from the DB (migration script below).
//  • Offline cache via shared_preferences: last successful list is stored as
//    JSON so the HomeScreen can show something useful while the network resolves.
//  • All callers import this file instead of talking to Supabase directly,
//    preventing duplicate queries and table-name drift.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Key used to persist the salon list in SharedPreferences.
const _kCacheKey = 'cached_salon_list';

/// Milliseconds before a cached result is considered stale (15 minutes).
const _kCacheTtlMs = 15 * 60 * 1000;
const _kCacheTimestampKey = 'cached_salon_list_ts';

class SalonRepository {
  SalonRepository._();
  static final SalonRepository instance = SalonRepository._();

  final _client = Supabase.instance.client;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Fetch the salon list.
  ///
  /// Strategy:
  ///   1. Try the network. On success, refresh the cache.
  ///   2. If the network throws, fall back to the cache so the UI isn't blank.
  ///
  /// [gender] – 'Male' | 'Female' | null (show all)
  /// [search] – free-text filter on name / address
  Future<List<Map<String, dynamic>>> fetchSalons({
    String? gender,
    String search = '',
    int limit = 20,
  }) async {
    try {
      final data = await _fetchFromNetwork(
          gender: gender, search: search, limit: limit);
      await _writeCache(data);
      return data;
    } catch (e) {
      debugPrint('[SalonRepository] Network error, falling back to cache: $e');
      return _readCache();
    }
  }

  /// Same as [fetchSalons] but always goes to the network (used for search
  /// where stale results would be confusing).
  Future<List<Map<String, dynamic>>> searchSalons({
    String? gender,
    required String search,
  }) async {
    try {
      return await _fetchFromNetwork(
          gender: gender, search: search, limit: 50);
    } catch (e) {
      debugPrint('[SalonRepository] Search network error: $e');
      // Fall back to filtering the cache locally
      final cached = await _readCache();
      if (search.isEmpty) return cached;
      final q = search.toLowerCase();
      return cached.where((s) {
        return (s['name'] ?? '').toString().toLowerCase().contains(q) ||
            (s['address'] ?? '').toString().toLowerCase().contains(q);
      }).toList();
    }
  }

  /// Fetch a single salon with reviews embedded.
  Future<Map<String, dynamic>?> fetchSalonById(dynamic salonId) async {
    try {
      return await _client
          .from('barber_shops')
          .select('*, reviews(rating)')
          .eq('id', salonId)
          .maybeSingle();
    } catch (e) {
      debugPrint('[SalonRepository] fetchSalonById error: $e');
      return null;
    }
  }

  /// Returns `true` when the cache is still warm (< 15 min old).
  Future<bool> isCacheFresh() async {
    final prefs = await SharedPreferences.getInstance();
    final ts = prefs.getInt(_kCacheTimestampKey) ?? 0;
    return DateTime.now().millisecondsSinceEpoch - ts < _kCacheTtlMs;
  }

  /// Clears the cached salon list (call after a user refreshes manually).
  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kCacheKey);
    await prefs.remove(_kCacheTimestampKey);
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _fetchFromNetwork({
    String? gender,
    String search = '',
    int limit = 20,
  }) async {
    // NOTE: `barber_shops` is the ONE canonical table for salons.
    var query = _client
        .from('barber_shops')
        .select('*, reviews(rating)');

    if (gender == 'Male') {
      query =
          query.or('target_gender.eq.Male,target_gender.eq.Unisex');
    } else if (gender == 'Female') {
      query =
          query.or('target_gender.eq.Female,target_gender.eq.Unisex');
    }

    if (search.trim().isNotEmpty) {
      final pattern = '%${search.trim()}%';
      query =
          query.or('name.ilike.$pattern,address.ilike.$pattern');
    }

    final response = await query.limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _writeCache(List<Map<String, dynamic>> salons) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Store only the fields the card UI needs (keep size small).
      final slim = salons
          .map((s) => {
                'id': s['id'],
                'name': s['name'],
                'address': s['address'],
                'rating': s['rating'],
                'is_open': s['is_open'],
                'image_urls': s['image_urls'],
                'latitude': s['latitude'],
                'longitude': s['longitude'],
                'target_gender': s['target_gender'],
                'reviews': s['reviews'],
                'shop_phone': s['shop_phone'],
                'owner_id': s['owner_id'],
              })
          .toList();
      await prefs.setString(_kCacheKey, jsonEncode(slim));
      await prefs.setInt(_kCacheTimestampKey,
          DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('[SalonRepository] Cache write error: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCacheKey);
      if (raw == null) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('[SalonRepository] Cache read error: $e');
      return [];
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Supabase migration SQL – run this once in the Supabase SQL editor
// to consolidate the two salon tables:
//
// -- 1. Copy any rows that exist only in `salons` into `barber_shops`
// INSERT INTO barber_shops (name, address, rating, created_at)
//   SELECT name, address, rating, created_at
//   FROM salons s
//   WHERE NOT EXISTS (
//     SELECT 1 FROM barber_shops b WHERE b.name = s.name AND b.address = s.address
//   );
//
// -- 2. Drop the now-redundant table
// DROP TABLE IF EXISTS salons;
//
// -- 3. Unique partial index to prevent duplicate slot bookings
//    (guards against simultaneous inserts at the DB level)
// CREATE UNIQUE INDEX IF NOT EXISTS uix_booking_slot
//   ON bookings (salon_id, booking_date)
//   WHERE status NOT IN ('cancelled', 'rejected');
// ─────────────────────────────────────────────────────────────────────────────
