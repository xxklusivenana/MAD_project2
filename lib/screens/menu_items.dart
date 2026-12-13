import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'food_description.dart';
import 'checkout_cart.dart';
import 'menu_items.dart';
import '/rule/menu.dart';
import 'checkout_cart.dart';
import 'customer_home.dart';
import 'driver_dashboard.dart';
import '/main.dart';
import 'settings.dart';
import 'food_description.dart';
import 'payment.dart';
import 'settings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/logic/fcm_service.dart';

class MenuItemsPage extends StatefulWidget {
  const MenuItemsPage({
    super.key,
    required this.restaurantId,
    required this.restaurantName,
    required this.isRestaurantOpen,
    this.canEdit = false,
  });

  final String restaurantId;
  final String restaurantName;
  final bool isRestaurantOpen;
  final bool canEdit;

  @override
  State<MenuItemsPage> createState() => _MenuItemsPageState();
}

class _MenuItemsPageState extends State<MenuItemsPage> {
  late final _menuItems = FirebaseFirestore.instance
      .collection('restaurants')
      .doc(widget.restaurantId)
      .collection('menuItems');

  late final _menuStream = _menuItems.snapshots();
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

    Future<void> _update([QueryDocumentSnapshot? document]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => MenuItemEditor(
        restaurantId: widget.restaurantId,
        menuItems: _menuItems,
        document: document,
      ),
    );
  }

  Future<void> _delete(String id) async {
    try {
      await _menuItems.doc(id).delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu item deleted.')),
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: ${error.code}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(title: Text(widget.restaurantName)),
      body: Column(
        children: [
          if (!widget.isRestaurantOpen)
            Container(
              color: Colors.pink,
              padding: const EdgeInsets.all(8.0),
              child: const Text(
                'This restaurant is closed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search menu items',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
            Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButton<String>(
              value: _selectedCategory,
              isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All')),
                DropdownMenuItem(value: 'Burgers', child: Text('Burgers')),
                DropdownMenuItem(value: 'Chicken', child: Text('Chicken')),
                DropdownMenuItem(value: 'Sides', child: Text('Sides')),
                DropdownMenuItem(value: 'Pastas', child: Text('Pastas')),
                DropdownMenuItem(value: 'Desserts', child: Text('Desserts')),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedCategory = value!;
                });
              },
            ),
          ),
          
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _menuStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Menu could not load.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final documents = snapshot.data!.docs;
                if (documents.isEmpty) {
                  return const Center(
                    child: Text('No menu items yet. Tap + to make one.'),
                  );
                }

                final search = _searchController.text.trim().toLowerCase();
                final filteredDocs = documents.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final category = (data['category'] ?? '').toString();
                  final matchesSearch = name.contains(search);
                  final matchesCategory =
                      _selectedCategory == 'All' || category == _selectedCategory;
                  return matchesSearch && matchesCategory;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return const Center(child: Text('No matching menu items.'));
                }

                return ListView.builder(
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final document = filteredDocs[index];
                    final data = document.data() as Map<String, dynamic>;
                    final name = data['name'];
                    final price = data['price'];
                    final category = data['category'] ?? 'General';
                    final isAvailable = data['isAvailable'] ?? true;

                    if (name is! String ||
                        name.trim().isEmpty ||
                        price is! num ||
                        !price.isFinite ||
                        price < 0) {
                      return ListTile(
                        title: Text('Invalid item ${document.id}: check name/price.'),
                      );
                    }

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: const Icon(Icons.fastfood, size: 32),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('$category • \$${price.toStringAsFixed(2)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAvailable ? 'Available' : 'Sold Out',
                              style: TextStyle(
                                color: isAvailable ? Colors.black 
                                  : Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (widget.canEdit)
                            IconButton(
                              tooltip: 'Edit item',
                              icon: const Icon(Icons.edit),
                              onPressed: () => _update(document),
                            ),
                            if (widget.canEdit)
                            IconButton(
                              tooltip: 'Delete item',
                              icon: const Icon(Icons.delete),
                              onPressed: () => _delete(document.id),
                            ),
                          ],
                        ),
                        onTap: (!isAvailable || !widget.isRestaurantOpen || widget.canEdit)
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => FoodDescriptionPage(
                                      restaurantId: widget.restaurantId,
                                      restaurantName: widget.restaurantName,
                                      menuItemId: document.id,
                                      name: name,
                                      price: price.toDouble(),
                                      description: (data['description'] ?? '').toString(),
                                      imageUrl: (data['imageUrl'] ?? '').toString(),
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
      floatingActionButton: 
      widget.canEdit ?
      FloatingActionButton(
        onPressed: () => _update(),
        child: const Icon(Icons.add),
                    )
          : null,
      bottomNavigationBar: const AppMenuBar(currentIndex: 1),
    );
  }
}

class MenuItemEditor extends StatefulWidget {
  const MenuItemEditor({
    super.key,
    required this.restaurantId,
    required this.menuItems,
    this.document,
  });

  final String restaurantId;
  final CollectionReference menuItems;
  final QueryDocumentSnapshot? document;

  @override
  State<MenuItemEditor> createState() => _MenuItemEditorState();
}

class _MenuItemEditorState extends State<MenuItemEditor> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, dynamic>? _existingData =
      widget.document?.data() as Map<String, dynamic>?;

  late final _name = TextEditingController(
    text: _existingData?['name'] as String? ?? '',
  );
  late final _category = TextEditingController(
    text: _existingData?['category'] as String? ?? 'Burgers',
  );
  late final _price = TextEditingController(
    text: _existingData?['price']?.toString() ?? '',
  );
  late bool _isAvailable = _existingData?['isAvailable'] as bool? ?? true;

  var _saving = false;
  String? _saveError;

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final data = <String, Object>{
      'restaurantId': widget.restaurantId,
      'name': _name.text.trim(),
      'category': _category.text.trim(),
      'price': double.parse(_price.text.trim()),
      'isAvailable': _isAvailable,
      'imageUrl': '',
    };
    try {
      final document = widget.document;
      if (document == null) {
        await widget.menuItems.add(data);
      } else {
        await widget.menuItems.doc(document.id).update(data);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } on FirebaseException catch (error) {
      debugPrint('Save failed (${error.code}): ${error.message}');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.document == null ? 'Add Menu Item' : 'Edit Menu Item',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Item Name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter an item name' : null,
                ),
                TextFormField(
                  controller: _category,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Category'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a category' : null,
                ),
                TextFormField(
                  controller: _price,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price'),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    return amount == null || !amount.isFinite || amount < 0
                        ? 'Enter a valid price' : null;
                  },
                ),
                SwitchListTile(
                  title: const Text('Available'),
                  value: _isAvailable,
                  onChanged: _saving ? null : (val) => setState(() => _isAvailable = val),
                ),
                if (_saveError != null)
                  Text(_saveError!, style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  )),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving' : 'Save'),
                ),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}