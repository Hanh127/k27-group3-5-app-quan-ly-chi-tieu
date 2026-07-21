import os
import json
from pathlib import Path
import pymongo
from pymongo import MongoClient
import mongomock

MONGO_URI = os.getenv('MONGO_URI', 'mongodb://localhost:27017/')
DB_NAME = 'quan_ly_chi_tieu'
STORE_FILE = Path(__file__).resolve().parent.parent / 'mongo_store.json'

_client = None
_is_mock = False

class PersistentMockCollection:
    def __init__(self, collection, store_file):
        self._col = collection
        self._store_file = store_file
        self._load()

    def _load(self):
        if self._store_file.exists():
            try:
                with open(self._store_file, 'r', encoding='utf-8') as f:
                    data = json.load(f)
                    col_name = self._col.name
                    if col_name in data and isinstance(data[col_name], list):
                        self._col.delete_many({})
                        if data[col_name]:
                            self._col.insert_many(data[col_name])
            except Exception as e:
                print(f"Load storage warning: {e}")

    def _save(self):
        try:
            db = self._col.database
            data = {}
            for name in db.list_collection_names():
                docs = list(db[name].find({}, {'_id': 0}))
                data[name] = docs
            with open(self._store_file, 'w', encoding='utf-8') as f:
                json.dump(data, f, ensure_ascii=False, indent=2)
        except Exception as e:
            print(f"Save storage warning: {e}")

    def find(self, *args, **kwargs):
        return self._col.find(*args, **kwargs)

    def find_one(self, *args, **kwargs):
        return self._col.find_one(*args, **kwargs)

    def insert_one(self, document, *args, **kwargs):
        res = self._col.insert_one(document, *args, **kwargs)
        self._save()
        return res

    def insert_many(self, documents, *args, **kwargs):
        res = self._col.insert_many(documents, *args, **kwargs)
        self._save()
        return res

    def update_one(self, filter, update, *args, **kwargs):
        res = self._col.update_one(filter, update, *args, **kwargs)
        self._save()
        return res

    def update_many(self, filter, update, *args, **kwargs):
        res = self._col.update_many(filter, update, *args, **kwargs)
        self._save()
        return res

    def delete_one(self, filter, *args, **kwargs):
        res = self._col.delete_one(filter, *args, **kwargs)
        self._save()
        return res

    def delete_many(self, filter, *args, **kwargs):
        res = self._col.delete_many(filter, *args, **kwargs)
        self._save()
        return res

    def count_documents(self, filter, *args, **kwargs):
        return self._col.count_documents(filter, *args, **kwargs)

    def aggregate(self, pipeline, *args, **kwargs):
        return self._col.aggregate(pipeline, *args, **kwargs)


def get_db():
    global _client, _is_mock
    if _client is None:
        if 'mongodb+srv://' in MONGO_URI or MONGO_URI != 'mongodb://localhost:27017/':
            try:
                _client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=3000)
                _client.admin.command('ping')
                _is_mock = False
                print(f"Connected to remote MongoDB: {MONGO_URI}")
            except Exception as e:
                print(f"Could not connect to remote MongoDB: {e}. Using persistent Mongo engine.")
                _client = mongomock.MongoClient()
                _is_mock = True
        else:
            try:
                test_client = MongoClient('mongodb://localhost:27017/', serverSelectionTimeoutMS=1500)
                test_client.admin.command('ping')
                _client = test_client
                _is_mock = False
                print("Connected to local MongoDB (localhost:27017)")
            except Exception:
                print("Local MongoDB server not detected. Activated persistent MongoDB Engine...")
                _client = mongomock.MongoClient()
                _is_mock = True

    return _client[DB_NAME]


def get_users_collection():
    db = get_db()
    col = db['users']
    if _is_mock:
        return PersistentMockCollection(col, STORE_FILE)
    return col


def get_transactions_collection():
    db = get_db()
    col = db['transactions']
    if _is_mock:
        return PersistentMockCollection(col, STORE_FILE)
    return col


def get_notifications_collection():
    db = get_db()
    col = db['notifications']
    if _is_mock:
        return PersistentMockCollection(col, STORE_FILE)
    return col
