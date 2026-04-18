import 'package:flutter/material.dart';
import 'track_me_screen.dart';
import 'sos_history.dart';
import 'community.dart';
import 'report.dart';
import 'profile.dart';

import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {

  String name = "User";
  String locationText = "Fetching location...";

  int countdown = 0;
  Timer? sosTimer;
  bool isCounting = false;

  StreamSubscription? alertSubscription;
  final Set<String> _shownAlertIds = {};

  @override
  void initState() {
    super.initState();
    loadUserName();
    loadLocation();
    listenToAlerts();
  }

  void loadUserName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      var doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() => name = doc["name"] ?? "User");
      }
    } catch (_) {}
  }

  void loadLocation() async {
    try {
      Position pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          locationText =
          "${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}";
        });
      }
    } catch (_) {
      if (mounted) setState(() => locationText = "Location unavailable");
    }
  }

  void startSOSCountdown() {
    if (isCounting) return;
    setState(() {
      countdown = 5;
      isCounting = true;
    });

    sosTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => countdown--);
      if (countdown == 0) {
        timer.cancel();
        isCounting = false;
        triggerSOS();
      }
    });
  }

  void cancelSOS() {
    sosTimer?.cancel();
    setState(() {
      isCounting = false;
      countdown = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("SOS Cancelled")),
    );
  }

  Future<void> triggerSOS() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      Position position = await Geolocator.getCurrentPosition();
      String location =
          "https://maps.google.com/?q=${position.latitude},${position.longitude}";

      var contactsSnapshot = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .collection("contacts")
          .get();

      List<String> phones = contactsSnapshot.docs
          .map((doc) => doc["phone"] as String)
          .toList();

      List<String> targetUIDs = [];
      for (var phone in phones) {
        var query = await FirebaseFirestore.instance
            .collection("users")
            .where("phone", isEqualTo: phone)
            .get();
        for (var doc in query.docs) {
          targetUIDs.add(doc.id);
        }
      }

      await FirebaseFirestore.instance.collection("alerts").add({
        "from": user.uid,
        "to": targetUIDs,
        "location": location,
        "status": "active",
        "time": FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance.collection("sos_history").add({
        "uid": user.uid,
        "title": "Emergency SOS Triggered",
        "type": "SOS",
        "status": "Active",
        "location": location,
        "time": FieldValue.serverTimestamp(),
      });

      if (phones.isNotEmpty) {
        String message =
            "🚨 EMERGENCY! I need help.\nMy location: $location";
        String smsUri =
            "sms:${phones.join(",")}?body=${Uri.encodeComponent(message)}";
        await launchUrl(Uri.parse(smsUri));
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("🚨 SOS Activated")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
  }

  void listenToAlerts() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    alertSubscription = FirebaseFirestore.instance
        .collection("alerts")
        .where("to", arrayContains: user.uid)
        .where("status", isEqualTo: "active")
        .orderBy("time", descending: true)
        .snapshots()
        .listen((snapshot) {
      for (var change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          if (!_shownAlertIds.contains(change.doc.id)) {
            _shownAlertIds.add(change.doc.id);
            showAlertPopup(change.doc.data() as Map<String, dynamic>);
          }
        }
      }
    });
  }

  void showAlertPopup(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("🚨 Emergency Alert"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Your contact needs help!"),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                final uri = Uri.parse(data["location"] ?? "");
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              },
              child: Text(
                data["location"] ?? "",
                style: const TextStyle(
                  color: Color(0xFF185FA5),
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    sosTimer?.cancel();
    alertSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(

      appBar: AppBar(
        backgroundColor: const Color(0xFF185FA5),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Hello, $name",
                style: const TextStyle(fontSize: 16)),
            Text(locationText,
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            GestureDetector(
              onLongPress: startSOSCountdown,
              onTap: isCounting ? cancelSOS : null,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                  color: Colors.red.shade700,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Column(
                  children: [
                    isCounting
                        ? Text("$countdown",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold))
                        : const Text("SOS",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 4)),
                    const SizedBox(height: 4),
                    Text(
                      isCounting
                          ? "Tap to cancel"
                          : "Hold to send emergency alert",
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text("Report Incident"),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ReportScreen())),
              ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.my_location),
                label: const Text("Track Me"),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const TrackMeScreen())),
              ),
            ),

            const SizedBox(height: 24),

            const Text("Emergency Helplines",
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),

            const SizedBox(height: 12),

            helplineRow("Police", "100", Colors.red.shade700),
            helplineRow("Ambulance", "108", Colors.orange.shade700),
            helplineRow("Women Helpline", "1091",
                const Color(0xFF185FA5)),
            helplineRow("Disaster Mgmt", "1078",
                Colors.green.shade700),
          ],
        ),
      ),

      bottomNavigationBar: Container(
        height: 64,
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
              icon: const Icon(Icons.history),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(
                      builder: (_) => const SOSHistoryScreen())),
            ),
            IconButton(
              icon: const Icon(Icons.groups),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(
                      builder: (_) => const CommunityScreen())),
            ),
            IconButton(
              icon: const Icon(Icons.home,
                  size: 32, color: Color(0xFF185FA5)),
              onPressed: () {},
            ),
            IconButton(
              icon: const Icon(Icons.report),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ReportScreen())),
            ),
            IconButton(
              icon: const Icon(Icons.person),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(
                      builder: (_) => const ProfileScreen())),
            ),
          ],
        ),
      ),
    );
  }

  Widget helplineRow(String name, String number, Color color) {
    return GestureDetector(
      onTap: () async {
        final Uri callUri = Uri(scheme: 'tel', path: number);
        if (await canLaunchUrl(callUri)) await launchUrl(callUri);
      },
      child: Container(
        padding:
        const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          border:
          Border(bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
              BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(name)),
            Text(number,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}