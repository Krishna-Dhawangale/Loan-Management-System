from flask import Flask, request, jsonify
from flask_cors import CORS
import sqlite3
import json

app = Flask(__name__)
CORS(app)

# Database path
DB_PATH = 'loan_management.db'

def get_db():
    global conn
    if conn is None:
        conn = sqlite3.connect(DB_PATH, check_same_thread=False)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA journal_mode=WAL")
    return conn

conn = None

def init_db():
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS customers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT UNIQUE NOT NULL
        )
    """)
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS loans (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER,
            amount REAL NOT NULL,
            interest_rate REAL NOT NULL,
            start_date TEXT NOT NULL,
            balance REAL NOT NULL,
            FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
        )
    """)
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS repayments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            loan_id INTEGER,
            amount REAL NOT NULL,
            date TEXT NOT NULL,
            FOREIGN KEY (loan_id) REFERENCES loans(id) ON DELETE CASCADE
        )
    """)
    conn.commit()

# Customers endpoints
@app.route('/customers', methods=['GET', 'POST'])
def customers():
    conn = get_db()
    cursor = conn.cursor()
    if request.method == 'POST':
        data = request.json
        try:
            cursor.execute("INSERT INTO customers (name, email) VALUES (?, ?)", (data['name'], data['email']))
            conn.commit()
            return jsonify({'id': cursor.lastrowid}), 201
        except sqlite3.IntegrityError as e:
            return jsonify({'error': 'Email already exists'}), 400
        except Exception as e:
            return jsonify({'error': str(e)}), 500
    else:
        cursor.execute("SELECT * FROM customers")
        rows = cursor.fetchall()
        return jsonify([dict(row) for row in rows])

@app.route('/customers/<int:id>', methods=['DELETE'])
def delete_customer(id):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("DELETE FROM customers WHERE id = ?", (id,))
    conn.commit()
    return '', 204

# Loans endpoints
@app.route('/loans', methods=['GET', 'POST'])
def loans():
    conn = get_db()
    cursor = conn.cursor()
    if request.method == 'POST':
        data = request.json
        balance = float(data['amount']) * (1 + float(data['interest_rate']) / 100)
        cursor.execute("INSERT INTO loans (customer_id, amount, interest_rate, start_date, balance) VALUES (?, ?, ?, ?, ?)",
                       (data['customer_id'], data['amount'], data['interest_rate'], data['start_date'], balance))
        conn.commit()
        return jsonify({'id': cursor.lastrowid}), 201
    else:
        cursor.execute("SELECT * FROM loans")
        rows = cursor.fetchall()
        return jsonify([dict(row) for row in rows])

@app.route('/loans/<int:id>', methods=['DELETE'])
def delete_loan(id):
    conn = get_db()
    cursor = conn.cursor()
    cursor.execute("DELETE FROM loans WHERE id = ?", (id,))
    conn.commit()
    return '', 204

# Repayments endpoints
@app.route('/repayments', methods=['GET', 'POST'])
def repayments():
    conn = get_db()
    cursor = conn.cursor()
    if request.method == 'POST':
        data = request.json
        cursor.execute("INSERT INTO repayments (loan_id, amount, date) VALUES (?, ?, ?)", (data['loan_id'], data['amount'], data['date']))
        # Update loan balance
        cursor.execute("UPDATE loans SET balance = balance - ? WHERE id = ?", (data['amount'], data['loan_id']))
        conn.commit()
        return jsonify({'id': cursor.lastrowid}), 201
    else:
        cursor.execute("SELECT * FROM repayments")
        rows = cursor.fetchall()
        return jsonify([dict(row) for row in rows])

if __name__ == '__main__':
    init_db()
    app.run(debug=True)
