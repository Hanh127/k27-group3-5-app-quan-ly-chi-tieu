import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
django.setup()

from api.mongo import get_users_collection, get_db

try:
    db = get_db()
    # Ping db
    db.command('ping')
    print("Successfully connected to MongoDB!")

    col = get_users_collection()
    col.update_one(
        {'username': 'admin'},
        {'$set': {
            'username': 'admin',
            'password': 'admin123',
            'phone': '0000000000',
            'email': 'admin@app.com',
            'gender': 'maleDark',
            'role': 'admin'
        }},
        upsert=True
    )
    print("Admin user successfully created in MongoDB database 'quan_ly_chi_tieu'!")
except Exception as e:
    print(f"Error connecting to MongoDB: {e}")
