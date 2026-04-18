import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

class SOSHistoryScreen extends StatelessWidget {
  const SOSHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Not logged in")),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF185FA5),
        foregroundColor: Colors.white,
        title: const Text("SOS History"),
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection("sos_history")
            .where("uid", isEqualTo: currentUser.uid)
            .orderBy("time", descending: true)
            .snapshots(),
        builder: (context, snapshot) {

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No SOS history yet."));
          }

          List allItems = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: allItems.length,
            itemBuilder: (context, index) {
              var item =
              allItems[index].data() as Map<String, dynamic>;

              String title = item["title"] ?? "Event";
              String location = item["location"] ?? "";
              String status = item["status"] ?? "Resolved";
              String type = item["type"] ?? "SOS";
              String timeText = item["time"] != null
                  ? item["time"].toDate().toString().substring(0, 16)
                  : "Unknown time";

              Color badgeColor = Colors.red.shade100;
              Color badgeTextColor = Colors.red.shade800;
              if (type == "Alert") {
                badgeColor = Colors.orange.shade100;
                badgeTextColor = Colors.orange.shade800;
              } else if (type == "Check-in") {
                badgeColor = Colors.green.shade100;
                badgeTextColor = Colors.green.shade800;
              }

              bool hasLocation = location.startsWith("http");

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                        children: [
                          Text(timeText,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(type,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: badgeTextColor,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      Text(title,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500)),

                      const SizedBox(height: 3),

                      Row(
                        children: [
                          // tappable location link
                          if (hasLocation)
                            GestureDetector(
                              onTap: () async {
                                final uri = Uri.parse(location);
                                if (await canLaunchUrl(uri)) {
                                  await launchUrl(uri);
                                }
                              },
                              child: const Text(
                                "View location",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF185FA5),
                                  decoration:
                                  TextDecoration.underline,
                                ),
                              ),
                            )
                          else
                            const Text("Location unavailable",
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey)),

                          const Text(" · ",
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey)),

                          Text(status,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                        ],
                      ),

                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}