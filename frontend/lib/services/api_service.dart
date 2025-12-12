import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/user.dart';
import '../models/product.dart';

class ApiService {
  final String baseUrl;

  ApiService({required this.baseUrl});

  Future<User> register(String username, String password, String? email) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/register'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'password': password,
        'email': email,
      }),
    );

    if (response.statusCode == 201) {
      final data = json.decode(response.body);
      return User.fromJson(data['user']);
    } else {
      throw Exception('Registrasi gagal: ${response.body}');
    }
  }

  Future<User> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/login'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'username': username,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return User.fromJson(data['user']);
    } else {
      throw Exception('Login gagal: ${response.body}');
    }
  }

  Future<List<Product>> getProducts({String? search, String? category}) async {
    final uri = Uri.parse('$baseUrl/api/products').replace(queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (category != null && category.isNotEmpty) 'category': category,
    });

    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final data = json.decode(response.body);

      // Case 1: API mengirim { "products": [ ... ] }
      if (data is Map && data.containsKey('products')) {
        return (data['products'] as List)
            .map((json) => Product.fromJson(json))
            .toList();
      }

      // Case 2: API mengirim [ ... ]
      if (data is List) {
        return data.map((json) => Product.fromJson(json)).toList();
      }

      throw Exception("Format respons tidak dikenali");
    } else {
      throw Exception('Gagal mengambil produk');
    }
  }

  Future<List<String>> getCategories() async {
    final response =
        await http.get(Uri.parse('$baseUrl/api/products/categories'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return List<String>.from(data['categories']);
    } else {
      throw Exception('Gagal mengambil kategori');
    }
  }

  Future<Map<String, dynamic>> checkout(
    int userId,
    List<Map<String, dynamic>> items,
    String paymentMethod,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/checkout'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'user_id': userId,
        'items': items,
        'payment_method': paymentMethod,
      }),
    );

    if (response.statusCode == 201) {
      return json.decode(response.body);
    } else {
      throw Exception('Checkout gagal: ${response.body}');
    }
  }
}
