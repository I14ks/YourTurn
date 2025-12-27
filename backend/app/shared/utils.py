import random
import string
from app.extensions import bcrypt # Импортируем из extensions

# Убираем bcrypt = Bcrypt(), так как он теперь в extensions.py

def generate_code(length=6) -> str:
    return ''.join(random.choices(string.digits, k=length))

def hash_password(password: str) -> str:
    return bcrypt.generate_password_hash(password).decode('utf-8')

def verify_password(password: str, hashed: str) -> bool:
    return bcrypt.check_password_hash(hashed, password)
