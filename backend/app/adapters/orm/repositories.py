from typing import Optional, List
from app.domain.user.models import User
from .models import UserORM, Chat, Message  # <-- Добавлено Chat, Message
from app.extensions import db
from sqlalchemy.exc import IntegrityError
from sqlalchemy import or_


class UserSQLAlchemyRepo:
    def get_by_email(self, email: str) -> Optional[User]:
        # ... (твой существующий код) ...
        orm = UserORM.query.filter_by(email=email).first()
        return orm.to_domain() if orm else None

    def get_by_id(self, id: int) -> Optional[User]:
        # ... (твой существующий код) ...
        # ИЗМЕНЕНО: Используем .get() для поиска по PKey, это быстрее
        orm = UserORM.query.get(id)
        return orm.to_domain() if orm else None

    def get_by_reset_token(self, token: str) -> Optional[User]:
        # ... (твой существующий код) ...
        orm = UserORM.query.filter_by(reset_token=token).first()
        return orm.to_domain() if orm else None

    def save(self, user: User) -> None:
        # ... (твой существующий код) ...
        orm = None
        if user.id:
            orm = UserORM.query.get(user.id)
        if not orm:
            orm = UserORM.query.filter_by(email=user.email).first()
        if orm:
            # Обновление
            orm.email_confirmed = user.email_confirmed
            orm.role = user.role
            orm.confirmation_code = user.confirmation_code
            orm.confirmation_code_expires = user.confirmation_code_expires
            orm.reset_code = user.reset_code
            orm.reset_code_expires = user.reset_code_expires
            orm.password_hash = user.password_hash

            # ИЗМЕНЕНО: Обновляем новые поля
            orm.first_name = user.first_name
            orm.last_name = user.last_name
            orm.about_me = user.about_me
            orm.phone = user.phone
            orm.date_of_birth = user.date_of_birth
            orm.avatar_file = user.avatar_file
            orm.photo_url_1 = user.photo_url_1
            orm.photo_url_2 = user.photo_url_2

        else:
            # Создание
            orm = UserORM.from_domain(user)
            db.session.add(orm)

        try:
            db.session.commit()
            # Устанавливаем ID обратно в доменную модель
            if user.id is None:
                user.id = orm.id
        except IntegrityError as e:
            db.session.rollback()
            # Проверяем, не была ли это ошибка уникальности телефона
            if "users_phone_key" in str(e) or "users.phone" in str(e):
                raise ValueError("Этот номер телефона уже используется.")
            # Или email
            if "users_email_key" in str(e) or "users.email" in str(e):
                raise ValueError("Этот email уже используется.")
            raise e


# --- ДОБАВЛЕНЫ НОВЫЕ РЕПОЗИТОРИИ ДЛЯ ЧАТА (SQL) ---
# ... (Остальная часть файла repositories.py без изменений) ...
from app.domain.chat.models import Chat as DomainChat, Message as DomainMessage


class ChatRepository:
    """Репозиторий для работы с чатами (SQL)."""

    def get_by_id(self, chat_id: int) -> Optional[DomainChat]:
        orm = Chat.query.get(chat_id)
        return orm.to_domain() if orm else None

    def find_by_users(self, user_A_id: int, user_B_id: int) -> Optional[DomainChat]:
        """Находит чат между двумя пользователями."""
        u1, u2 = min(user_A_id, user_B_id), max(user_A_id, user_B_id)
        orm = Chat.query.filter_by(user_A_id=u1, user_B_id=u2).first()
        return orm.to_domain() if orm else None

    def create(self, user_A_id: int, user_B_id: int) -> DomainChat:
        """Создает новый чат в SQL."""
        u1, u2 = min(user_A_id, user_B_id), max(user_A_id, user_B_id)
        try:
            orm = Chat(user_A_id=u1, user_B_id=u2)
            db.session.add(orm)
            db.session.commit()
            return orm.to_domain()
        except IntegrityError:
            db.session.rollback()
            # Если чат уже существует (гонка), просто возвращаем его
            return self.find_by_users(user_A_id, user_B_id)

    def get_user_chats(self, user_id: int) -> List[DomainChat]:
        """Получает список всех чатов, в которых участвует пользователь."""
        orms = Chat.query.filter(
            or_(Chat.user_A_id == user_id, Chat.user_B_id == user_id)
        ).all()
        return [orm.to_domain() for orm in orms]


class MessageRepository:
    """Репозиторий для работы с сообщениями (SQL)."""

    def create(self, chat_id: int, sender_id: int, content: str) -> DomainMessage:
        """Создает новое сообщение."""
        orm = Message(chat_id=chat_id, sender_id=sender_id, content=content)
        db.session.add(orm)
        db.session.commit()
        return orm.to_domain()

    def get_by_chat_id(self, chat_id: int, limit: int = 50, offset: int = 0) -> List[DomainMessage]:
        """Получает сообщения для чата (с пагинацией)."""
        orms = Message.query.filter_by(chat_id=chat_id) \
            .order_by(Message.timestamp.desc()) \
            .limit(limit) \
            .offset(offset) \
            .all()
        # Возвращаем в хронологическом порядке (старые -> новые)
        return [orm.to_domain() for orm in reversed(orms)]