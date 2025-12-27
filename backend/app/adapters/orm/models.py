from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import Column, Integer, String, Boolean, DateTime, Text, ForeignKey
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.extensions import db
from datetime import datetime


# db = SQLAlchemy()

class UserORM(db.Model):
    __tablename__ = 'users'

    id = Column(Integer, primary_key=True)
    email = Column(String(120), unique=True, nullable=False)
    password_hash = Column(String(128), nullable=False)
    email_confirmed = Column(Boolean, default=False)
    role = Column(String(20), default='guest', nullable=False)
    confirmation_code = Column(String(6))
    confirmation_code_expires = Column(DateTime)
    reset_code = Column(String(6))
    reset_code_expires = Column(DateTime)

    # --- ДОБАВЛЕНЫ ПОЛЯ ПРОФИЛЯ ---
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    about_me = Column(Text, nullable=True)
    phone = Column(String(20), nullable=True, unique=True, index=True)
    date_of_birth = Column(DateTime, nullable=True)
    avatar_file = Column(String(255), nullable=False) # Обязательное поле
    photo_url_1 = Column(String(255), nullable=True) # Опциональное
    photo_url_2 = Column(String(255), nullable=True) # Опциональное
    # --- КОНЕЦ ДОБАВЛЕННЫХ ПОЛЕЙ ---


    # ДОБАВЛЕНО: Связи для чата
    messages_sent = relationship('Message', foreign_keys='Message.sender_id', back_populates='sender')

    # Связь с чатами (для получения списка чатов пользователя)
    # chats = ... (можно реализовать через M2M, но проще через Chat.user_A/user_B)

    def to_domain(self) -> 'User':
        from app.domain.user.models import User
        # ИЗМЕНЕНО: Передаем все поля в доменную модель
        return User(
            id=self.id,
            email=self.email,
            password_hash=self.password_hash,
            email_confirmed=self.email_confirmed,
            role=self.role,
            confirmation_code=self.confirmation_code,
            confirmation_code_expires=self.confirmation_code_expires,
            reset_code=self.reset_code,
            reset_code_expires=self.reset_code_expires,
            # Новые поля
            first_name=self.first_name,
            last_name=self.last_name,
            about_me=self.about_me,
            phone=self.phone,
            date_of_birth=self.date_of_birth,
            avatar_file=self.avatar_file,
            photo_url_1=self.photo_url_1,
            photo_url_2=self.photo_url_2
        )

    @classmethod
    def from_domain(cls, user: 'User') -> 'UserORM':
        orm = cls()
        orm.email = user.email
        orm.password_hash = user.password_hash
        orm.email_confirmed = user.email_confirmed
        orm.role = user.role
        orm.confirmation_code = user.confirmation_code
        orm.confirmation_code_expires = user.confirmation_code_expires
        orm.reset_code = user.reset_code
        orm.reset_code_expires = user.reset_code_expires

        # ИЗМЕНЕНО: Обновляем из доменной модели
        orm.first_name = user.first_name
        orm.last_name = user.last_name
        orm.about_me = user.about_me
        orm.phone = user.phone
        orm.date_of_birth = user.date_of_birth
        orm.avatar_file = user.avatar_file
        orm.photo_url_1 = user.photo_url_1
        orm.photo_url_2 = user.photo_url_2

        return orm


# --- ДОБАВЛЕНЫ НОВЫЕ МОДЕЛИ ДЛЯ ЧАТА (SQL) ---
# ... (Остальная часть файла models.py без изменений) ...
class Chat(db.Model):
    """
    Модель чата (SQL). Создается, когда Neo4j сообщает о матче.
    """
    __tablename__ = 'chats'

    id = Column(Integer, primary_key=True)
    # Гарантируем порядок A < B для простоты поиска
    user_A_id = Column(Integer, ForeignKey('users.id'), nullable=False, index=True)
    user_B_id = Column(Integer, ForeignKey('users.id'), nullable=False, index=True)
    created_at = Column(DateTime, server_default=func.now())

    # Связи
    messages = relationship('Message', back_populates='chat', cascade="all, delete-orphan")
    user_A = relationship('UserORM', foreign_keys=[user_A_id])
    user_B = relationship('UserORM', foreign_keys=[user_B_id])

    __table_args__ = (db.UniqueConstraint('user_A_id', 'user_B_id', name='_user_pair_uc'),)

    def to_domain(self):
        from app.domain.chat.models import Chat as DomainChat
        return DomainChat(
            id=self.id,
            user_A_id=self.user_A_id,
            user_B_id=self.user_B_id,
            created_at=self.created_at
        )


class Message(db.Model):
    """
    Модель сообщения (SQL).
    """
    __tablename__ = 'messages'

    id = Column(Integer, primary_key=True)
    chat_id = Column(Integer, ForeignKey('chats.id'), nullable=False, index=True)
    sender_id = Column(Integer, ForeignKey('users.id'), nullable=False, index=True)
    content = Column(Text, nullable=False)
    timestamp = Column(DateTime, server_default=func.now(), index=True)

    # Связи
    chat = relationship('Chat', back_populates='messages')
    sender = relationship('UserORM', back_populates='messages_sent')

    def to_domain(self):
        from app.domain.chat.models import Message as DomainMessage
        return DomainMessage(
            id=self.id,
            chat_id=self.chat_id,
            sender_id=self.sender_id,
            content=self.content,
            timestamp=self.timestamp
        )