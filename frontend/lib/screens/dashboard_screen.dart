import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/user.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../widgets/product_card.dart';
import '../widgets/cart_dialog.dart';
import '../widgets/checkout_dialog.dart';

class DashboardScreen extends StatefulWidget {
  final User user;
  final VoidCallback onLogout;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.onLogout,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Product> _products = [];
  List<CartItem> _cartItems = [];
  List<String> _categories = [];
  String _selectedCategory = '';
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _loadCategories();
  }

  Future<void> _loadProducts() async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final products = await apiService.getProducts(
        search: _searchQuery,
        category: _selectedCategory.isEmpty ? null : _selectedCategory,
      );
      setState(() {
        _products = products;
        _isLoading = false;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadCategories() async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final categories = await apiService.getCategories();
      setState(() {
        _categories = categories;
      });
    } catch (e) {
      // Ignore category loading error
    }
  }

  void _addToCart(Product product) {
    final existingItemIndex = _cartItems.indexWhere(
      (item) => item.product.id == product.id,
    );

    if (existingItemIndex != -1) {
      if (_cartItems[existingItemIndex].quantity < product.stock) {
        setState(() {
          _cartItems[existingItemIndex].quantity++;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stok tidak mencukupi')),
        );
      }
    } else {
      if (product.stock > 0) {
        setState(() {
          _cartItems.add(CartItem(product: product));
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stok habis')),
        );
      }
    }
  }

  void _removeFromCart(CartItem cartItem) {
    setState(() {
      _cartItems.remove(cartItem);
    });
  }

  void _updateQuantity(CartItem cartItem, int newQuantity) {
    if (newQuantity > 0 && newQuantity <= cartItem.product.stock) {
      setState(() {
        cartItem.quantity = newQuantity;
      });
    } else if (newQuantity == 0) {
      _removeFromCart(cartItem);
    }
  }

  Future<void> _checkout() async {
    if (_cartItems.isEmpty) return;

    final result = await showDialog(
      context: context,
      builder: (context) => CheckoutDialog(
        cartItems: _cartItems,
        userId: widget.user.id,
      ),
    );

    if (result == true) {
      setState(() {
        _cartItems.clear();
      });
      await _loadProducts(); // Refresh products to update stock
    }
  }

  void _showCart() {
    showDialog(
      context: context,
      builder: (context) => CartDialog(
        cartItems: _cartItems,
        onRemove: _removeFromCart,
        onUpdateQuantity: _updateQuantity,
        onCheckout: _checkout,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Toko Rizki'),
        actions: [
          IconButton(
            icon: Badge(
              label: Text(_cartItems.length.toString()),
              child: const Icon(Icons.shopping_cart),
            ),
            onPressed: _showCart,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              widget.onLogout();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
                _loadProducts();
              },
            ),
          ),
          if (_categories.isNotEmpty)
            SizedBox(
              height: 50,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(
                        label: const Text('Semua'),
                        selected: _selectedCategory.isEmpty,
                        onSelected: (_) {
                          setState(() {
                            _selectedCategory = '';
                          });
                          _loadProducts();
                        },
                      ),
                    );
                  }
                  final category = _categories[index - 1];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(category),
                      selected: _selectedCategory == category,
                      onSelected: (_) {
                        setState(() {
                          _selectedCategory = category;
                        });
                        _loadProducts();
                      },
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? const Center(
                        child: Text('Tidak ada produk ditemukan'),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 0.7,
                        ),
                        itemCount: _products.length,
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          return ProductCard(
                            product: product,
                            onAddToCart: () => _addToCart(product),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: _cartItems.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _checkout,
              label: Text(
                'Checkout (${_cartItems.length})',
                style: const TextStyle(color: Colors.white),
              ),
              icon: const Icon(Icons.shopping_bag, color: Colors.white),
            )
          : null,
    );
  }
}
