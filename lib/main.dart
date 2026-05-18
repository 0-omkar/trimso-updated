// lib/main.dart
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:uuid/uuid.dart';

import 'login_page.dart';
import 'home_page.dart';
import 'owner_home_page.dart';
import 'fill_profile_page.dart';
import 'admin_page.dart';
import 'firebase_options.dart';
import 'admin_dashboard.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// 🎨 THEME: Main App Color
const Color primaryTeal = Color(0xFF147D73);

// Background handler – must be top-level function
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("📬 Background FCM message: ${message.notification?.title ?? 'no title'}");

  // If the push notification tells us it's a booking request, ring the phone!
  if (message.data['type'] == 'booking_request') {
    // CallKit removed as per user request
  }
}
final ValueNotifier<bool> isHardcodedAdminNotifier = ValueNotifier(false);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 0. Load environment variables from the bundled .env asset
  await dotenv.load(fileName: '.env');

  // 1. Initialize Supabase – credentials come from .env, not source code
  try {
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    );
  } catch (e) {
    debugPrint('❌ Supabase initialization failed: $e');
  }

  // 2. Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // ── FCM setup starts here ───────────────────────────────────────
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Request permission (important for iOS – Android usually grants by default)
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint('User granted permission: ${settings.authorizationStatus}');
    // ────────────────────────────────────────────────────────────────

  } catch (e) {
    debugPrint("❌ Firebase initialization failed: $e");
  }

  FlutterCallkitIncoming.onEvent.listen((CallEvent? event) async {
    switch (event?.event) {
      case Event.actionCallAccept:

        debugPrint('✅ Barber Accepted the Booking!');
        break;
      case Event.actionCallDecline:

        debugPrint('❌ Barber Declined the Booking!');
        break;
      default:
        break;
    }
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Salon App',
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: primaryTeal,
        scaffoldBackgroundColor: Colors.grey[50],
        textTheme: GoogleFonts.poppinsTextTheme(ThemeData.light().textTheme),
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.teal)
            .copyWith(secondary: primaryTeal),
        useMaterial3: true,
      ),
      // 🚀 Point home to the new SplashScreen instead of AuthWrapper
      home: const SplashScreen(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  // Helper to save FCM token after login
  Future<void> _saveFcmToken(BuildContext context, String userId) async {
    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) {
        await Supabase.instance.client
            .from('profiles')
            .update({'fcm_token': fcmToken})
            .eq('id', userId);

        debugPrint("FCM Token saved: $fcmToken");

        // Foreground message listener
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (!context.mounted) return;
          final title = message.notification?.title ?? 'New message';
          final body = message.notification?.body ?? '';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("$title\n$body"),
              backgroundColor: primaryTeal,
              duration: const Duration(seconds: 5),
            ),
          );
        });
      }
    } catch (e) {
      debugPrint("Error saving FCM token: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        // Log state changes for debugging
        if (snapshot.hasData) {
          debugPrint("🔑 AuthState Change: ${snapshot.data!.event}");
        }

        final session = snapshot.data?.session ?? Supabase.instance.client.auth.currentSession;
        final user = session?.user;

        // 1. Not Logged In -> Login Page
        if (user == null) {
          return const LoginPage();
        }

        // 2. Logged In -> Save token and fetch profile
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) _saveFcmToken(context, user.id);
        });

        // 3. Fetch role from DB – admin determined by user_type column, not email
        return FutureBuilder(
          future: Supabase.instance.client
              .from('profiles')
              .select('full_name, user_type')
              .eq('id', user.id)
              .maybeSingle(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child: SpinKitPulsingGrid(color: primaryTeal, size: 60.0),
                ),
              );
            }

            final profile = snap.data;

            // 4. Check user_type FIRST – admin/owner skip FillProfilePage entirely
            final String userType =
                (profile?['user_type'] ?? 'customer').toString().toLowerCase();

            if (userType == 'admin') {
              return const AdminNavigationWrapper();
            }

            // 5. Profile Incomplete -> Fill Profile (only for non-admin users)
            if (profile == null ||
                profile['full_name'] == null ||
                (profile['full_name'] as String).trim().isEmpty) {
              return const FillProfilePage();
            }

            // 6. Route remaining roles
            //    'barber' / 'owner' -> owner dashboard
            //    anything else      -> customer home
            if (userType == 'barber' || userType == 'owner') {
              return const OwnerHomePage();
            } else {
              return const HomePage();
            }
          },
        );
      },
    );
  }
}

// =======================================================
// UPDATED: INSTANT ANIMATED SPLASH SCREEN
// =======================================================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  final Color splashBgColor = const Color(0xFF1C8E8E);

  @override
  void initState() {
    super.initState();

    // 1. Sped up the total animation to a snappy 1.2 seconds
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    // 2. Logo fades in instantly (from 0ms to ~360ms)
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.3, curve: Curves.easeIn)),
    );

    // 3. The wave fires off immediately right after the fade (360ms to 1200ms)
    _scaleAnimation = Tween<double>(begin: 0.0, end: 50.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.3, 1.0, curve: Curves.easeInOutExpo)),
    );

    _controller.forward();

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const AuthWrapper(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 400),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _scaleAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: splashBgColor,
                    shape: BoxShape.circle,
                  ),
                ),
              );
            },
          ),

          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Image.asset(
                'assets/file_00000000e3d47209a901dd74614a9f90.png',
                width: 190,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}