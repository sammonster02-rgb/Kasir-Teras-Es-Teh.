import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../utils/pin_hasher.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _db;
  Database get db => _db!;

  Future<void> init() async {
    final path = p.join(await getDatabasesPath(), 'esteh_teras.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''CREATE TABLE users(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,role TEXT NOT NULL,pin_hash TEXT NOT NULL,pin_salt TEXT NOT NULL,is_active INTEGER NOT NULL DEFAULT 1,created_at INTEGER NOT NULL)''');
      await db.execute('''CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT UNIQUE NOT NULL,sort_order INTEGER DEFAULT 0,is_active INTEGER DEFAULT 1)''');
      await db.execute('''CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT,category_id INTEGER NOT NULL,name TEXT NOT NULL,description TEXT,image_path TEXT,is_active INTEGER DEFAULT 1,sort_order INTEGER DEFAULT 0,created_at INTEGER NOT NULL,FOREIGN KEY(category_id) REFERENCES categories(id))''');
      await db.execute('''CREATE TABLE product_variants(id INTEGER PRIMARY KEY AUTOINCREMENT,product_id INTEGER NOT NULL,name TEXT NOT NULL,price INTEGER NOT NULL,sort_order INTEGER DEFAULT 0,is_active INTEGER DEFAULT 1,FOREIGN KEY(product_id) REFERENCES products(id))''');
      await db.execute('''CREATE TABLE toppings(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT UNIQUE NOT NULL,price INTEGER NOT NULL,is_active INTEGER DEFAULT 1)''');
      await db.execute('''CREATE TABLE shifts(id INTEGER PRIMARY KEY AUTOINCREMENT,user_id INTEGER NOT NULL,opened_at INTEGER NOT NULL,closed_at INTEGER,opening_cash INTEGER NOT NULL DEFAULT 0,closing_cash INTEGER,expected_cash INTEGER,note TEXT)''');
      await db.execute('''CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT,receipt_no TEXT UNIQUE NOT NULL,shift_id INTEGER NOT NULL,user_id INTEGER NOT NULL,created_at INTEGER NOT NULL,subtotal INTEGER NOT NULL,discount_type TEXT,discount_value INTEGER DEFAULT 0,discount_amount INTEGER DEFAULT 0,tax_amount INTEGER DEFAULT 0,rounding INTEGER DEFAULT 0,total INTEGER NOT NULL,payment_method TEXT NOT NULL,cash_received INTEGER,change_amount INTEGER,status TEXT DEFAULT 'selesai',void_reason TEXT,voided_by INTEGER,voided_at INTEGER,note TEXT)''');
      await db.execute('''CREATE TABLE transaction_items(id INTEGER PRIMARY KEY AUTOINCREMENT,transaction_id INTEGER NOT NULL,product_id INTEGER,variant_id INTEGER,product_name TEXT NOT NULL,variant_name TEXT NOT NULL,unit_price INTEGER NOT NULL,qty INTEGER NOT NULL,sugar_level TEXT,ice_level TEXT,note TEXT,line_total INTEGER NOT NULL)''');
      await db.execute('''CREATE TABLE held_orders(id INTEGER PRIMARY KEY AUTOINCREMENT,label TEXT,payload TEXT NOT NULL,created_at INTEGER NOT NULL)''');
      await db.execute('''CREATE TABLE app_settings(key TEXT PRIMARY KEY,value TEXT)''');
      await db.execute('''CREATE TABLE ingredients(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT UNIQUE NOT NULL,unit TEXT NOT NULL,stock REAL NOT NULL DEFAULT 0,min_stock REAL NOT NULL DEFAULT 0)''');
      await db.execute('''CREATE TABLE recipes(id INTEGER PRIMARY KEY AUTOINCREMENT,variant_id INTEGER NOT NULL,ingredient_id INTEGER NOT NULL,qty REAL NOT NULL)''');
      await db.execute('''CREATE TABLE stock_movements(id INTEGER PRIMARY KEY AUTOINCREMENT,ingredient_id INTEGER NOT NULL,type TEXT NOT NULL,qty REAL NOT NULL,note TEXT,ref_transaction_id INTEGER,created_at INTEGER NOT NULL)''');
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final user in [{'name':'Owner','role':'owner','pin':'123456'},{'name':'Kasir','role':'kasir','pin':'1111'}]) {
        final salt = createSalt();
        await db.insert('users', {'name':user['name'],'role':user['role'],'pin_hash':hashPin(user['pin']!,salt),'pin_salt':salt,'created_at':now});
      }
    });
    await _seedMenu();
  }

  Future<void> _seedMenu() async {
    final count = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM products')) ?? 0;
    if (count > 0) return;
    final raw = await rootBundle.loadString('assets/seed/menu_es_teh_teras.json');
    final menu = jsonDecode(raw) as List<dynamic>;
    for (final item in menu) {
      final map = item as Map<String,dynamic>;
      var rows = await db.query('categories', where:'name=?', whereArgs:[map['category']]);
      final catId = rows.isEmpty
          ? await db.insert('categories', {'name':map['category']})
          : rows.first['id'] as int;
      final productId = await db.insert('products', {'category_id':catId,'name':map['name'],'created_at':DateTime.now().millisecondsSinceEpoch});
      for (final v in map['variants'] as List<dynamic>) {
        await db.insert('product_variants', {'product_id':productId,'name':v['name'],'price':v['price']});
      }
    }
  }

  Future<Map<String,Object?>?> login(String pin) async {
    final users = await db.query('users', where:'is_active=1');
    for (final u in users) {
      if (verifyPin(pin, u['pin_salt'] as String, u['pin_hash'] as String)) return u;
    }
    return null;
  }

  Future<List<Map<String,Object?>>> catalog() => db.rawQuery('''
    SELECT p.id,p.name,p.category_id,c.name category,v.id variant_id,v.name variant_name,v.price
    FROM products p JOIN categories c ON c.id=p.category_id
    JOIN product_variants v ON v.product_id=p.id
    WHERE p.is_active=1 AND v.is_active=1 ORDER BY c.sort_order,p.sort_order,p.name,v.sort_order
  ''');

  Future<int> saveSale({required int userId, required int shiftId, required List<Map<String,dynamic>> cart, required String method, required int received, required int total}) async {
    return db.transaction((txn) async {
      final now = DateTime.now();
      final day = '${now.year.toString().padLeft(4,'0')}${now.month.toString().padLeft(2,'0')}${now.day.toString().padLeft(2,'0')}';
      final count = Sqflite.firstIntValue(await txn.rawQuery("SELECT COUNT(*) FROM transactions WHERE receipt_no LIKE ?", ['ETT-$day-%'])) ?? 0;
      final receipt = 'ETT-$day-${(count+1).toString().padLeft(4,'0')}';
      final subtotal = cart.fold<int>(0,(s,i)=>s+(i['price'] as int)*(i['qty'] as int));
      final id = await txn.insert('transactions', {'receipt_no':receipt,'shift_id':shiftId,'user_id':userId,'created_at':now.millisecondsSinceEpoch,'subtotal':subtotal,'total':total,'payment_method':method,'cash_received':method=='tunai'?received:null,'change_amount':method=='tunai'?received-total:null});
      for (final item in cart) {
        await txn.insert('transaction_items', {'transaction_id':id,'product_id':item['productId'],'variant_id':item['variantId'],'product_name':item['name'],'variant_name':item['variant'],'unit_price':item['price'],'qty':item['qty'],'sugar_level':item['sugar'],'ice_level':item['ice'],'line_total':(item['price'] as int)*(item['qty'] as int)});
      }
      return id;
    });
  }
}
