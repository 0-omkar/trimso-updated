import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';

import 'login_page.dart';
import 'home_page.dart';
import 'owner_home_page.dart';
import 'fill_profile_page.dart';
import 'firebase_options.dart';
import 'admin_dashboard.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const Color primaryTeal = Color(0xFF147D73);

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint(
      "📬 Background FCM message: ${message.notification?.title ?? 'no title'}");

  if (message.data['type'] == 'booking_request') {}
}

final ValueNotifier<bool> isHardcodedAdminNotifier = ValueNotifier(false);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  try {
    await Supabase.initialize(
      url: dotenv.env['SUPABASE_URL']!,
      anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    );
  } catch (e) {
    debugPrint('❌ Supabase initialization failed: $e');
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint('User granted permission: ${settings.authorizationStatus}');
  } catch (e) {
    debugPrint("❌ Firebase initialization failed: $e");
  }

  if (Platform.isAndroid) {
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
  }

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
      builder: (context, child) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            final FocusScopeNode currentFocus = FocusScope.of(context);
            if (!currentFocus.hasPrimaryFocus && currentFocus.focusedChild != null) {
              FocusManager.instance.primaryFocus?.unfocus();
            }
          },
          child: child,
        );
      },
      home: const SplashScreen(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  Future<void> _saveFcmToken(BuildContext context, String userId) async {
    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) {
        await Supabase.instance.client
            .from('profiles')
            .update({'fcm_token': fcmToken}).eq('id', userId);

        debugPrint("FCM Token saved: $fcmToken");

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
        if (snapshot.hasData) {
          debugPrint("🔑 AuthState Change: ${snapshot.data!.event}");
        }

        final session = snapshot.data?.session ??
            Supabase.instance.client.auth.currentSession;
        final user = session?.user;

        if (user == null) {
          return const LoginPage();
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) _saveFcmToken(context, user.id);
        });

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

            final String userType =
                (profile?['user_type'] ?? 'customer').toString().toLowerCase();

            if (userType == 'admin') {
              return const AdminNavigationWrapper();
            }

            if (profile == null ||
                profile['full_name'] == null ||
                (profile['full_name'] as String).trim().isEmpty) {
              return const FillProfilePage();
            }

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

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  final Color splashBgColor = const Color(0xFF1C8E8E);

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.0, 0.3, curve: Curves.easeIn)),
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 50.0).animate(
      CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.3, 1.0, curve: Curves.easeInOutExpo)),
    );

    _controller.forward();

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const AuthWrapper(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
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
