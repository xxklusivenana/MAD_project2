//Home page with some food and resturants start
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/firebase_options.dart';
import 'menu_items.dart';
import '/rule/menu.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/logic/fcm_service.dart';




Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'The Food Runner',
    home: RestaurantsPage(),
  ));
}

class RestaurantsPage extends StatefulWidget {
  const RestaurantsPage({super.key});

  @override
  State<RestaurantsPage> createState() => _RestaurantsPageState();
}

class _RestaurantsPageState extends State<RestaurantsPage> {
  final _restaurants = FirebaseFirestore.instance.collection('restaurants');
  late final _restaurantStream = _restaurants.snapshots();
  final _searchController = TextEditingController();
  bool _onlyOpen = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Restaurants'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.person_2_outlined),
            onPressed: _logout,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search restaurants...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Open Now Only'),
                  selected: _onlyOpen,
                  onSelected: (value) => setState(() => _onlyOpen = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _restaurantStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final documents = snapshot.data!.docs;
                if (documents.isEmpty) {
                  return const Center(child: Text('No restaurants found.'));
                }

                final search = _searchController.text.trim().toLowerCase();
                final filteredDocs = documents.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final food = (data['food'] ?? '').toString().toLowerCase();
                  final isOpen = data['isOpen'] ?? true;

                  final matchesSearch = name.contains(search) || food.contains(search);
                  final matchesOpen = !_onlyOpen || isOpen == true;
                  return matchesSearch && matchesOpen;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return const Center(child: Text('No matching restaurants.'));
                }

                return ListView.builder(
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final document = filteredDocs[index];
                    final data = document.data() as Map<String, dynamic>;
                    final name = (data['name'] ?? 'Restaurant').toString();
                    final food = (data['food'] ?? 'General').toString();
                    final isOpen = data['isOpen'] ?? true;

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: const Icon(Icons.menu_book, size: 32),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(food),
                        trailing: Text(
                          isOpen ? 'Open' : 'Closed',
                          style: TextStyle(
                            color: isOpen ? Colors.green : Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MenuItemsPage(
                                restaurantId: document.id,
                                restaurantName: name,
                                isRestaurantOpen: isOpen == true,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
            bottomNavigationBar: const AppMenuBar(currentIndex: 0),

    );
  }
}