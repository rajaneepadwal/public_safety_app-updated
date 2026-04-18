import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {

  TextEditingController postText = TextEditingController();
  String selectedFilter = "All";
  List filterOptions = ["All", "Safety Tips", "Alerts", "Updates"];

  void writePost() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Write a Post"),
          content: TextField(
            controller: postText,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: "Share a safety tip or alert...",
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () async {
                if (postText.text.trim().isEmpty) return;

                final user = FirebaseAuth.instance.currentUser;
                if (user == null) return;

                // fetch real name from Firestore
                var userDoc = await FirebaseFirestore.instance
                    .collection("users")
                    .doc(user.uid)
                    .get();
                String userName = userDoc.exists
                    ? (userDoc["name"] ?? "Anonymous")
                    : "Anonymous";

                await FirebaseFirestore.instance
                    .collection("community_posts")
                    .add({
                  "text": postText.text.trim(),
                  "uid": user.uid,
                  "userName": userName,
                  "time": FieldValue.serverTimestamp(),
                  "likes": 0,
                  "likedBy": [],
                  "category": selectedFilter == "All"
                      ? "General"
                      : selectedFilter,
                });

                postText.clear();
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text("Post"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF185FA5),
        foregroundColor: Colors.white,
        title: const Text("Community"),
      ),
      body: Column(
        children: [

          // Category filter chips
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: filterOptions.length,
              itemBuilder: (context, index) {
                String option = filterOptions[index];
                bool isSelected = selectedFilter == option;

                return GestureDetector(
                  onTap: () => setState(() => selectedFilter = option),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFE6F1FB)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF185FA5)
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Text(
                      option,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected
                            ? const Color(0xFF185FA5)
                            : Colors.grey,
                        fontWeight: isSelected
                            ? FontWeight.w500
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Write post button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF185FA5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: writePost,
                child: const Text("+ Write a post"),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Posts feed
          Expanded(
            child: StreamBuilder(
              stream: FirebaseFirestore.instance
                  .collection("community_posts")
                  .orderBy("time", descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                      child: Text("No posts yet. Be the first!"));
                }

                List allPosts = snapshot.data!.docs;

                List showPosts = allPosts.where((post) {
                  var data = post.data() as Map<String, dynamic>;
                  if (selectedFilter == "All") return true;
                  return data["category"] == selectedFilter;
                }).toList();

                if (showPosts.isEmpty) {
                  return const Center(
                      child: Text("No posts in this category."));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: showPosts.length,
                  itemBuilder: (context, index) {
                    var post =
                    showPosts[index].data() as Map<String, dynamic>;
                    String postId = showPosts[index].id;
                    final currentUid =
                        FirebaseAuth.instance.currentUser?.uid;

                    String userName = post["userName"] ?? "Anonymous";
                    String text = post["text"] ?? "";
                    int likes = post["likes"] ?? 0;
                    List likedBy =
                        (post["likedBy"] as List?) ?? [];
                    bool alreadyLiked =
                        currentUid != null && likedBy.contains(currentUid);
                    String initials = userName.isNotEmpty
                        ? userName[0].toUpperCase()
                        : "A";

                    String timeAgo = "just now";
                    if (post["time"] != null) {
                      DateTime postTime = post["time"].toDate();
                      int minutes =
                          DateTime.now().difference(postTime).inMinutes;
                      if (minutes < 1) {
                        timeAgo = "just now";
                      } else if (minutes < 60) {
                        timeAgo = "$minutes min ago";
                      } else {
                        int hours = minutes ~/ 60;
                        timeAgo = "$hours hr ago";
                      }
                    }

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
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor:
                                  const Color(0xFF185FA5),
                                  child: Text(initials,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12)),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(userName,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500)),
                                    Text(timeAgo,
                                        style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey)),
                                  ],
                                ),
                              ],
                            ),

                            const SizedBox(height: 8),
                            Text(text,
                                style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 8),

                            // Like button with deduplication
                            GestureDetector(
                              onTap: alreadyLiked
                                  ? null
                                  : () {
                                if (currentUid == null) return;
                                FirebaseFirestore.instance
                                    .collection("community_posts")
                                    .doc(postId)
                                    .update({
                                  "likes": likes + 1,
                                  "likedBy":
                                  FieldValue.arrayUnion(
                                      [currentUid]),
                                });
                              },
                              child: Row(
                                children: [
                                  Icon(
                                    alreadyLiked
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    size: 16,
                                    color: alreadyLiked
                                        ? Colors.red
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    "$likes helpful",
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: alreadyLiked
                                            ? Colors.red
                                            : Colors.grey),
                                  ),
                                ],
                              ),
                            ),

                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}