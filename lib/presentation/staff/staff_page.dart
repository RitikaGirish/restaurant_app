import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../login/screenlogin.dart';
import 'package:restaurant_app/presentation/settings/settingspage.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Add Firebase Auth
import 'package:cloud_firestore/cloud_firestore.dart'; // Add Cloud Firestore

class StaffPage extends StatefulWidget {
  final String staffName;
  final String staffRole;

  const StaffPage({super.key, required this.staffName, required this.staffRole});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  // --- Firebase Firestore Instance ---
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance; // For logout

  // --- State Variables ---
  int selectedTableIndex = -1; // Local index for UI selection
  
  // Store selected menu items with their full data (including price and quantity)
  // Key: MenuItem Firestore Document ID, Value: Map of item details including quantity
  final Map<String, Map<String, dynamic>> _selectedItemsWithDetails = {}; 
  
  // Track current order details for the active table
  String? _currentOrderId; // Firestore document ID for the order
  String _orderStatus = 'Pending'; // Local state for display
  String? _currentTableDocId; // Firestore document ID for the table status

  // --- Controllers for Bill Generation (manual input for GST/Discount, Bill ID now auto-generated) ---
  final TextEditingController _gstController = TextEditingController();
  final TextEditingController _discountController = TextEditingController();


  @override
  void initState() {
    super.initState();
    // No specific init for fetching needed here, StreamBuilders will handle it
  }

  // --- Modified Logout Function to use Firebase Auth ---
  void _logout() async {
    try {
      await _auth.signOut();
      if (!mounted) return; // Guard against using context if the widget is unmounted
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const Screenlogin()),
        (route) => false,
      );
    } catch (e) {
      _showSnackBar('Error logging out: ${e.toString()}');
    }
  }

  // --- Helper to show snack bar messages ---
  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  // --- Helper to convert 'table_X' to 'Table X' for display ---
  String _formatTableNumberForDisplay(String tableDocId) {
    if (tableDocId.startsWith('table_')) {
      return 'Table ${tableDocId.substring(6)}'; // Extracts number after 'table_'
    }
    return tableDocId; // Return as is if not in expected format
  }

  // --- Widget to build the table selection ---
  Widget _buildTableSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Select a Table:'),
        StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('tables').orderBy('__name__').snapshots(), // Order by document ID
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Error loading tables: ${snapshot.error}');
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Text('No tables found. Please set up tables in Firestore.');
            }

            return Wrap(
              spacing: 10,
              children: snapshot.data!.docs.asMap().entries.map((entry) {
                final index = entry.key; // Local index for ChoiceChip
                final tableDoc = entry.value;
                final tableData = tableDoc.data()! as Map<String, dynamic>;
                final isOccupied = tableData['isOccupied'] ?? false;
                
                // Get the display name for the table from its document ID
                final String tableDisplayName = _formatTableNumberForDisplay(tableDoc.id);

                return ChoiceChip(
                  label: Text(tableDisplayName),
                  selected: selectedTableIndex == index,
                  onSelected: (bool selected) {
                    if (!isOccupied || selectedTableIndex == index) { // Allow selecting if free or already selected
                      setState(() {
                        selectedTableIndex = selected ? index : -1;
                        _currentTableDocId = selected ? tableDoc.id : null; // Store Firestore doc ID
                        
                        // Reset order status and selected items when table changes,
                        // unless re-selecting the same occupied table to manage its order.
                        if (selected && isOccupied && tableData['currentOrderId'] != null) {
                            _currentOrderId = tableData['currentOrderId'];
                            // Fetch current order status to display
                            _firestore.collection('orders').doc(_currentOrderId).get().then((orderSnapshot) {
                                if (orderSnapshot.exists) {
                                    setState(() {
                                        _orderStatus = orderSnapshot.data()?['status'] ?? 'Unknown';
                                    });
                                }
                            });
                            // No need to clear selected items if managing an existing order
                        } else {
                            _currentOrderId = null;
                            _orderStatus = 'Pending';
                            _selectedItemsWithDetails.clear();
                        }
                      });
                    } else {
                      _showSnackBar('$tableDisplayName is currently occupied. Select it to manage its order.');
                    }
                  },
                  backgroundColor: isOccupied ? Colors.red[200] : Colors.green[200],
                  selectedColor: Colors.blue[400],
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // --- Widget to build the menu item selection ---
  Widget _buildMenuItemSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Select Menu Items:'),
        StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('menuItems').where('available', isEqualTo: true).orderBy('name').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Error loading menu: ${snapshot.error}');
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Text('No menu items available. Please add some in Manager Page.');
            }

            return Wrap(
              spacing: 10,
              children: snapshot.data!.docs.map((document) {
                final itemData = document.data()! as Map<String, dynamic>;
                final itemId = document.id; // Get Firestore document ID
                final itemName = itemData['name'] ?? 'Unknown Item';
                final itemPrice = (itemData['price'] ?? 0.0).toDouble();

                return FilterChip(
                  label: Text('$itemName (\$${itemPrice.toStringAsFixed(2)})'),
                  selected: _selectedItemsWithDetails.containsKey(itemId),
                  onSelected: (bool selected) {
                    setState(() {
                      if (selected) {
                        _selectedItemsWithDetails[itemId] = {
                          ...itemData,
                          'quantity': 1 // Default quantity to 1 when added
                        };
                      } else {
                        _selectedItemsWithDetails.remove(itemId);
                      }
                    });
                  },
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // --- Function to place an order to Firestore ---
  void _placeOrderToFirestore() async {
    if (selectedTableIndex == -1) {
      _showSnackBar('Please select a table.');
      return;
    }
    if (_selectedItemsWithDetails.isEmpty) {
      _showSnackBar('Please select at least one menu item.');
      return;
    }
    if (_currentTableDocId == null) {
      _showSnackBar('Error: Selected table ID not found.');
      return;
    }
    if (_currentOrderId != null) {
      _showSnackBar('An order is already active for this table. Mark it as delivered or generate bill first.');
      return;
    }

    try {
      // Prepare items for Firestore (List of Maps), including quantity
      List<Map<String, dynamic>> orderItems = _selectedItemsWithDetails.values.map((item) {
        return {
          'name': item['name'],
          'quantity': item['quantity'],
          'unitPrice': item['price'],
        };
      }).toList();

      // Create the order document
      final newOrderDoc = await _firestore.collection('orders').add({
        'orderId': _firestore.collection('orders').doc().id.substring(0, 8), // Using a short part of Firestore's auto-generated doc ID as orderId
        'tableNo': _currentTableDocId, // Store the table's document ID (e.g., 'table_1')
        'items': orderItems,
        'status': 'Pending', // Initial status
        'orderTime': FieldValue.serverTimestamp(),
        'staffName': widget.staffName, // Add staff who placed the order
        'staffRole': widget.staffRole,
      });

      _currentOrderId = newOrderDoc.id; // Store the Firestore document ID of the new order
      _orderStatus = 'Pending'; // Set initial status locally

      // Update table status to occupied
      await _firestore.collection('tables').doc(_currentTableDocId).update({
        'isOccupied': true,
        'currentOrderId': _currentOrderId, // Link the order to the table
        'lastOccupiedTime': FieldValue.serverTimestamp(),
      });

      _showSnackBar('Order placed successfully! Order ID: ${newOrderDoc.id}');
      setState(() {
        // No need to clear selected items here, as they might be used for quantity adjustment later
        // For simplicity, we clear them for a fresh start for the next order.
        _selectedItemsWithDetails.clear();
      });

    } catch (e) {
      _showSnackBar('Failed to place order: ${e.toString()}');
    }
  }

  // --- Function to mark order as delivered (update status in Firestore) ---
  void _markOrderAsDeliveredInFirestore() async {
    if (_currentOrderId == null) {
      _showSnackBar('No active order to mark as delivered.');
      return;
    }
    if (_orderStatus == 'Delivered' || _orderStatus == 'Cancelled') {
      _showSnackBar('Order is already $_orderStatus.');
      return;
    }

    try {
      await _firestore.collection('orders').doc(_currentOrderId).update({
        'status': 'Delivered',
      });
      _showSnackBar('Order marked as Delivered!');
      setState(() {
        _orderStatus = 'Delivered';
      });
    } catch (e) {
      _showSnackBar('Failed to mark order as delivered: ${e.toString()}');
    }
  }

  // --- Function to generate bill and reset table status ---
  void _generateBillAndReset() async {
    if (_currentOrderId == null) {
      _showSnackBar('No active order to generate bill for.');
      return;
    }
    if (_orderStatus != 'Delivered') {
      _showSnackBar('Order must be delivered before generating bill.');
      return;
    }
    if (_currentTableDocId == null) {
      _showSnackBar('Error: No table selected or linked to order.');
      return;
    }

    try {
      // Fetch the order details to get items, tableNo, etc.
      final orderDoc = await _firestore.collection('orders').doc(_currentOrderId).get();
      if (!orderDoc.exists) {
        _showSnackBar('Error: Order details not found for billing.');
        return;
      }
      final orderData = orderDoc.data()!;

      // Prepare bill data
      List<Map<String, dynamic>> billItems = List<Map<String, dynamic>>.from(orderData['items'] ?? []);
      
      // Calculate total for bill
      double itemTotal = 0;
      for (var item in billItems) {
        itemTotal += (item['quantity'] ?? 0) * (item['unitPrice'] ?? 0.0);
      }

      // Generate a unique bill ID using Firestore's auto-generated document ID
      final String autoGeneratedBillId = _firestore.collection('bills').doc().id.substring(0, 8); // Shortened for readability

      // Prompt for bill details (GST, Discount - Bill ID is now auto-generated)
      await showDialog(
        context: context,
        builder: (context) {
          // _billIdController.text is no longer needed for input, but can be used to display the generated ID
          _gstController.text = '5.0'; // Default GST
          _discountController.text = '0.0'; // Default Discount

          return AlertDialog(
            title: const Text('Generate Bill'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Generated Bill ID: $autoGeneratedBillId'), // Display the auto-generated ID
                TextField(controller: _gstController, decoration: const InputDecoration(labelText: 'GST %'), keyboardType: TextInputType.number),
                TextField(controller: _discountController, decoration: const InputDecoration(labelText: 'Discount Amount'), keyboardType: TextInputType.number),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  // Ensure values are parsed before closing dialog
                  Navigator.pop(context); // Close dialog
                },
                child: const Text('Confirm Bill'),
              ),
            ],
          );
        },
      );

      double gstRate = double.tryParse(_gstController.text) ?? 0.0;
      double discountAmount = double.tryParse(_discountController.text) ?? 0.0;


      // Create the bill document
      Map<String, dynamic> newBillData = {
        'orderId': orderData['orderId'], // Link to the original order ID
        'billId': autoGeneratedBillId, // Use the auto-generated ID
        'tableNo': orderData['tableNo'], // This will be 'Table X' from the order
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'time': DateFormat('HH:mm').format(DateTime.now()),
        'items': billItems,
        'gst': gstRate,
        'discount': discountAmount,
        'createdAt': FieldValue.serverTimestamp(),
        'staffName': widget.staffName, // Add staff who generated the bill
      };

      await _firestore.collection('bills').add(newBillData);

      // Show bill details dialog after creating the bill in Firestore
      if (mounted) {
        _showBillDetailsDialog(newBillData);
      }

      // Reset table status to available
      await _firestore.collection('tables').doc(_currentTableDocId).update({
        'isOccupied': false,
        'currentOrderId': null, // Clear linked order
      });

      // Delete the order from the active orders collection
      await _firestore.collection('orders').doc(_currentOrderId).delete();

      _showSnackBar('Bill generated and table reset!');
      setState(() {
        _currentOrderId = null;
        _orderStatus = 'Pending';
        _selectedItemsWithDetails.clear();
        selectedTableIndex = -1; // Deselect table
        _currentTableDocId = null;
      });

    } catch (e) {
      _showSnackBar('Failed to generate bill: ${e.toString()}');
    }
  }

  // Function to show bill details in a dialog (used by generateBillAndReset for preview)
  void _showBillDetailsDialog(Map<String, dynamic> bill) {
    double itemTotal = 0; 
    List<dynamic> items = bill['items'] as List<dynamic>? ?? [];
    for (var item in items) {
      if (item is Map<String, dynamic>) {
        itemTotal += (item['quantity'] ?? 0) * (item['unitPrice'] ?? 0.0);
      }
    }
    double gstAmount = itemTotal * ((bill['gst'] ?? 0.0) / 100);
    double grandTotal = itemTotal + gstAmount - (bill['discount'] ?? 0.0);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Bill Details"),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Order ID: ${bill['orderId'] ?? 'N/A'}"),
                Text("Bill No: ${bill['billId'] ?? 'N/A'}"),
                Text("Date: ${bill['date'] ?? 'N/A'}"),
                Text("Time: ${bill['time'] ?? 'N/A'}"),
                const SizedBox(height: 10),
                const Text("Items Ordered:", style: TextStyle(fontWeight: FontWeight.bold)),
                ...items.map<Widget>((item) {
                  if (item is Map<String, dynamic>) {
                    double total = (item['quantity'] ?? 0) * (item['unitPrice'] ?? 0.0);
                    return Text(
                      "${item['name'] ?? 'Unknown'} - Qty: ${item['quantity'] ?? 0}, Unit Price: \$${(item['unitPrice'] ?? 0.0).toStringAsFixed(2)}, Total: \$${total.toStringAsFixed(2)}",
                    );
                  }
                  return const SizedBox.shrink();
                }).toList(),
                const SizedBox(height: 10),
                Text("Subtotal: \$${itemTotal.toStringAsFixed(2)}"), 
                Text("GST (${(bill['gst'] ?? 0.0).toStringAsFixed(2)}%): \$${gstAmount.toStringAsFixed(2)}"),
                Text("Discount: \$${(bill['discount'] ?? 0.0).toStringAsFixed(2)}"),
                const Divider(),
                Text("Grand Total: \$${grandTotal.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Close"),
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
        title: Text(
          "${widget.staffRole}: ${widget.staffName}",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.blueAccent,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SettingsPage(role: 'staff'),
                  ),
                );
              } else if (value == 'logout') {
                _logout();
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, color: Colors.grey),
                    SizedBox(width: 8),
                    Text('Settings'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.exit_to_app, color: Colors.grey),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTableSelection(), // Use the Firebase-connected table selection
            const SizedBox(height: 20),
            _buildMenuItemSelection(), // Use the Firebase-connected menu item selection
            const SizedBox(height: 20),

            // Display selected items
            const Text('Selected Items:'),
            Wrap(
              spacing: 8.0,
              children: _selectedItemsWithDetails.entries.map((entry) {
                final itemId = entry.key;
                final itemData = entry.value;
                return Chip(
                  label: Text('${itemData['name']} (Qty: ${itemData['quantity']}) \$${(itemData['price'] ?? 0.0).toStringAsFixed(2)}'),
                  onDeleted: () {
                    setState(() {
                      _selectedItemsWithDetails.remove(itemId);
                    });
                  },
                );
              }).toList(),
            ),
            // Add buttons to adjust quantity for selected items (optional, but good UX)
            if (_selectedItemsWithDetails.isNotEmpty)
              Column(
                children: _selectedItemsWithDetails.entries.map((entry) {
                  final itemId = entry.key;
                  final itemData = entry.value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(itemData['name']),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove),
                              onPressed: () {
                                setState(() {
                                  if (itemData['quantity'] > 1) {
                                    itemData['quantity']--;
                                  } else {
                                    _selectedItemsWithDetails.remove(itemId); // Remove if quantity becomes 0
                                  }
                                });
                              },
                            ),
                            Text('${itemData['quantity']}'),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () {
                                setState(() {
                                  itemData['quantity']++;
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),


            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: selectedTableIndex != -1 && _selectedItemsWithDetails.isNotEmpty && _currentOrderId == null
                  ? _placeOrderToFirestore // Only enable if table selected, items selected, and no active order
                  : null,
              child: const Text('Place Order'),
            ),
            const SizedBox(height: 10),

            // Display current order status from Firestore (if an order is active for this table)
            _currentTableDocId != null
                ? StreamBuilder<DocumentSnapshot>(
                    stream: _firestore.collection('tables').doc(_currentTableDocId).snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Text('Error: ${snapshot.error}');
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const CircularProgressIndicator.adaptive();
                      }
                      if (!snapshot.hasData || !snapshot.data!.exists) {
                        return const Text('No active order for this table.');
                      }

                      final tableData = snapshot.data!.data() as Map<String, dynamic>;
                      final linkedOrderId = tableData['currentOrderId'];

                      if (linkedOrderId != null) {
                        return StreamBuilder<DocumentSnapshot>(
                          stream: _firestore.collection('orders').doc(linkedOrderId).snapshots(),
                          builder: (context, orderSnapshot) {
                            if (orderSnapshot.hasError) {
                              return Text('Error: ${orderSnapshot.error}');
                            }
                            if (orderSnapshot.connectionState == ConnectionState.waiting) {
                              return const CircularProgressIndicator.adaptive();
                            }
                            if (!orderSnapshot.hasData || !orderSnapshot.data!.exists) {
                              return const Text('Linked order not found or completed.');
                            }

                            final orderData = orderSnapshot.data!.data() as Map<String, dynamic>;
                            _orderStatus = orderData['status'] ?? 'Unknown'; // Update local status
                            _currentOrderId = orderSnapshot.data!.id; // Ensure currentOrderId is set

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Order ID: ${orderData['orderId'] ?? 'N/A'}'),
                                Text('Order Status: $_orderStatus'),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  onPressed: _orderStatus != 'Delivered' && _orderStatus != 'Cancelled'
                                      ? _markOrderAsDeliveredInFirestore
                                      : null,
                                  child: const Text('Mark as Delivered'),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  onPressed: _orderStatus == 'Delivered'
                                      ? _generateBillAndReset
                                      : null,
                                  child: const Text('Generate Bill'),
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        return const Text('No active order for this table.');
                      }
                    },
                  )
                : const Text('Select a table to manage its order.'),
          ],
        ),
      ),
    );
  }
}
