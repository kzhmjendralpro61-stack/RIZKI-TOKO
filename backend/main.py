from flask import Flask, request, jsonify, send_from_directory
from flask_cors import CORS
import mysql.connector
from mysql.connector import Error
from werkzeug.utils import secure_filename
import os
from dotenv import load_dotenv
import json

load_dotenv()

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter app

# Database configuration
db_config = {
    'host': os.getenv('DB_HOST', 'localhost'),
    'user': os.getenv('DB_USER', 'root'),
    'password': os.getenv('DB_PASSWORD', ''),
    'database': os.getenv('DB_NAME', 'toko_rizki'),
    'port': os.getenv('DB_PORT', 3306)
}

UPLOAD_FOLDER = 'uploads'
ALLOWED_EXTENSIONS = {'png', 'jpg', 'jpeg', 'gif'}

app.config['UPLOAD_FOLDER'] = UPLOAD_FOLDER
os.makedirs(UPLOAD_FOLDER, exist_ok=True)
def allowed_file(filename):
    return '.' in filename and filename.rsplit('.', 1)[1].lower() in ALLOWED_EXTENSIONS

def get_db_connection():
    try:
        connection = mysql.connector.connect(**db_config)
        return connection
    except Error as e:
        print(f"Error connecting to MySQL: {e}")
        return None

# Routes for Authentication
@app.route('/api/register', methods=['POST'])
def register():
    data = request.json
    username = data.get('username')
    password = data.get('password')  # Not hashed as requested
    email = data.get('email')
    
    if not username or not password:
        return jsonify({'error': 'Username dan password diperlukan'}), 400
    
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor()
        cursor.execute(
            "INSERT INTO users (username, password, email) VALUES (%s, %s, %s)",
            (username, password, email)
        )
        connection.commit()
        user_id = cursor.lastrowid
        
        return jsonify({
            'message': 'Registrasi berhasil',
            'user': {
                'id': user_id,
                'username': username,
                'email': email
            }
        }), 201
    except Error as e:
        return jsonify({'error': f'Registration failed: {str(e)}'}), 400
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

@app.route('/api/upload', methods=['POST'])
def upload_file():
    if 'file' not in request.files:
        return jsonify({'error': 'File tidak ditemukan'}), 400

    file = request.files['file']
    
    if file.filename == '':
        return jsonify({'error': 'Nama file kosong'}), 400

    if file and allowed_file(file.filename):
        filename = secure_filename(file.filename)
        filepath = os.path.join(app.config['UPLOAD_FOLDER'], filename)
        file.save(filepath)

        return jsonify({
            'message': 'Upload berhasil',
            'image_url': f'/uploads/{filename}'
        }), 201

    return jsonify({'error': 'Format file tidak diizinkan'}), 400

@app.route('/uploads/<path:filename>')
def serve_image(filename):
    return send_from_directory(app.config['UPLOAD_FOLDER'], filename)

@app.route('/api/login', methods=['POST'])
def login():
    data = request.json
    username = data.get('username')
    password = data.get('password')
    
    if not username or not password:
        return jsonify({'error': 'Username dan password diperlukan'}), 400
    
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor(dictionary=True)
        cursor.execute(
            "SELECT id, username, email FROM users WHERE username = %s AND password = %s",
            (username, password)
        )
        user = cursor.fetchone()
        
        if user:
            return jsonify({
                'message': 'Login berhasil',
                'user': user
            }), 200
        else:
            return jsonify({'error': 'Username atau password salah'}), 401
    except Error as e:
        return jsonify({'error': f'Login failed: {str(e)}'}), 500
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

# Routes for Products
@app.route('/api/products', methods=['GET'])
def get_products():
    search = request.args.get('search', '')
    category = request.args.get('category', '')
    
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor(dictionary=True)
        
        query = "SELECT * FROM products WHERE 1=1"
        params = []
        
        if search:
            query += " AND (name LIKE %s OR description LIKE %s)"
            params.extend([f'%{search}%', f'%{search}%'])
        
        if category:
            query += " AND category = %s"
            params.append(category)
        
        query += " ORDER BY name"
        
        cursor.execute(query, params)
        products = cursor.fetchall()
        
        return jsonify({'products': products}), 200
    except Error as e:
        return jsonify({'error': f'Failed to fetch products: {str(e)}'}), 500
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

@app.route('/api/products/categories', methods=['GET'])
def get_categories():
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor()
        cursor.execute("SELECT DISTINCT category FROM products WHERE category IS NOT NULL")
        categories = [row[0] for row in cursor.fetchall()]
        
        return jsonify({'categories': categories}), 200
    except Error as e:
        return jsonify({'error': f'Failed to fetch categories: {str(e)}'}), 500
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

# Routes for Orders/Cart
@app.route('/api/checkout', methods=['POST'])
def checkout():
    data = request.json
    user_id = data.get('user_id')
    items = data.get('items', [])
    payment_method = data.get('payment_method')
    
    if not user_id or not items or not payment_method:
        return jsonify({'error': 'Data tidak lengkap'}), 400
    
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor()
        
        # Calculate total amount
        total_amount = 0
        for item in items:
            cursor.execute("SELECT price FROM products WHERE id = %s", (item['product_id'],))
            product = cursor.fetchone()
            if product:
                total_amount += product[0] * item['quantity']
        
        # Create order
        cursor.execute(
            "INSERT INTO orders (user_id, total_amount, payment_method) VALUES (%s, %s, %s)",
            (user_id, total_amount, payment_method)
        )
        order_id = cursor.lastrowid
        
        # Create order items and update stock
        for item in items:
            cursor.execute(
                "INSERT INTO order_items (order_id, product_id, quantity, price) VALUES (%s, %s, %s, (SELECT price FROM products WHERE id = %s))",
                (order_id, item['product_id'], item['quantity'], item['product_id'])
            )
            
            # Update stock
            cursor.execute(
                "UPDATE products SET stock = stock - %s WHERE id = %s AND stock >= %s",
                (item['quantity'], item['product_id'], item['quantity'])
            )
        
        connection.commit()
        
        return jsonify({
            'message': 'Checkout berhasil',
            'order_id': order_id,
            'total_amount': total_amount
        }), 201
    except Error as e:
        connection.rollback()
        return jsonify({'error': f'Checkout failed: {str(e)}'}), 500
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

@app.route('/api/orders/<int:user_id>', methods=['GET'])
def get_user_orders(user_id):
    connection = get_db_connection()
    if not connection:
        return jsonify({'error': 'Database connection failed'}), 500
    
    try:
        cursor = connection.cursor(dictionary=True)
        cursor.execute("""
            SELECT o.*, 
                   GROUP_CONCAT(CONCAT(p.name, ' (', oi.quantity, 'x)') SEPARATOR ', ') as items
            FROM orders o
            LEFT JOIN order_items oi ON o.id = oi.order_id
            LEFT JOIN products p ON oi.product_id = p.id
            WHERE o.user_id = %s
            GROUP BY o.id
            ORDER BY o.created_at DESC
        """, (user_id,))
        
        orders = cursor.fetchall()
        return jsonify({'orders': orders}), 200
    except Error as e:
        return jsonify({'error': f'Failed to fetch orders: {str(e)}'}), 500
    finally:
        if connection.is_connected():
            cursor.close()
            connection.close()

if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)