import secrets
import logging
from typing import Optional
from datetime import datetime  # <-- ДОБАВЛЕНО
from .models import User
from .exceptions import (
    UserAlreadyExistsError, InvalidCodeError,
    UserNotFoundError, EmailNotConfirmedError,
    InvalidCredentialsError
)
from app.shared.utils import generate_code, hash_password, verify_password
from email_validator import validate_email, EmailNotValidError

# 💎 ИЗМЕНЕНО: Импортируем класс, а не экземпляр
from app.adapters.graph.driver import Neo4jDriver

# ❌ УДАЛЕНО: from app.extensions import neo4j_driver (вызывало цикл)

logger = logging.getLogger(__name__)


class UserService:
    # 💎 ИЗМЕНЕНО: Принимаем neo4j_driver_instance через конструктор
    def __init__(self, user_repository, email_service, neo4j_driver_instance: Neo4jDriver):
        self.user_repository = user_repository
        self.email_service = email_service
        self.neo4j_driver = neo4j_driver_instance  # <-- Сохраняем экземпляр
        logger.info("UserService инициализирован с Neo4jDriver.")

    def register_user(
            self,
            email: str,
            password: str,
            first_name: str,
            last_name: str,
            avatar_file: str,
            about_me: Optional[str] = None,
            phone: Optional[str] = None,
            date_of_birth: Optional[datetime] = None,
            photo_url_1: Optional[str] = None,
            photo_url_2: Optional[str] = None
    ) -> User:

        try:
            validate_email(email)
        except EmailNotValidError as err:
            print(err)
            raise ValueError("Невалидный email адрес")

        # ИЗМЕНЕНО: Проверка на существование вынесена в репозиторий (save)
        # для обработки IntegrityError
        # if self.user_repository.get_by_email(email):
        #    raise UserAlreadyExistsError("Email уже зарегистрирован")

        hashed_pw = hash_password(password)

        # ИЗМЕНЕНО: Создаем User со всеми полями
        user = User(
            id=None,
            email=email,
            password_hash=hashed_pw,
            first_name=first_name,
            last_name=last_name,
            avatar_file=avatar_file,
            about_me=about_me,
            phone=phone,
            date_of_birth=date_of_birth,
            photo_url_1=photo_url_1,
            photo_url_2=photo_url_2
        )

        code = generate_code()
        user.confirmation_code = code
        user.confirmation_code_expires = self._code_expires_in()

        try:
            self.user_repository.save(user)  # save() теперь установит user.id
        except ValueError as e:
            # Перехватываем ошибки уникальности из save()
            raise UserAlreadyExistsError(str(e))

        # 2. 💎 ИЗМЕНЕНО: Синхронизируем с Neo4j, используя self.neo4j_driver
        if user.id:
            try:
                # Используем self.neo4j_driver, который был внедрен
                with self.neo4j_driver.get_session() as session:
                    session.run(
                        """
                        MERGE (u:User {id: $user_id})
                        ON CREATE SET 
                            u.is_active = TRUE, 
                            u.created_at = datetime()
                        """,
                        user_id=user.id
                    )
                logger.info(f"Пользователь {user.id} ({email}) синхронизирован с Neo4j.")
            except Exception as e:
                logger.error(
                    f"КРИТИЧЕСКАЯ ОШИБКА: Не удалось синхронизировать пользователя {user.id} с Neo4j: {e}"
                )
        else:
            logger.error(f"Пользователь {email} был сохранен в SQL, но не получил ID.")

        # 3. Отправляем email
        self.email_service.send_confirmation_email(email, code)
        return user

    # ... (остальные методы класса без изменений) ...
    def confirm_email(self, user_id: int, code: str) -> User:
        user = self._get_user_by_id(user_id)
        if not user.is_code_valid(code, "confirmation"):
            raise InvalidCodeError("Неверный или просроченный код")

        user.email_confirmed = True
        if user.role == "guest":
            user.role = "user"

        user.clear_code("confirmation")
        self.user_repository.save(user)
        return user

    def authenticate(self, email: str, password: str) -> User:
        user = self._get_user_by_email(email)

        if not verify_password(password, user.password_hash):
            raise InvalidCredentialsError("Неверные учетные данные")

        if not user.email_confirmed:
            if user.role == "guest":
                raise EmailNotConfirmedError("Email не подтвержден")
            # Если это admin, но email не подтвержден (странно, но возможно),
            # мы можем пропустить его.
            # В данном сценарии 'guest' и 'not confirmed' - одно и то же.

        return user

    def request_password_reset(self, email: str) -> Optional[User]:
        user = self.user_repository.get_by_email(email)
        if not user:
            # Не раскрываем, существует ли email
            return None

        code = generate_code()
        user.reset_code = code
        user.reset_code_expires = self._code_expires_in()
        self.user_repository.save(user)
        self.email_service.send_password_reset_email(email, code)
        return user

    def verify_reset_code(self, email: str, code: str) -> str:
        user = self._get_user_by_email(email)

        if not user.is_code_valid(code, "reset"):
            raise InvalidCodeError("Неверный или просроченный код")

        # Очищаем код сброса
        user.reset_code = None
        user.reset_code_expires = None

        # Генерируем временный токен (живёт 5 минут)
        token = secrets.token_urlsafe(32)
        user.reset_token = token
        user.reset_token_expires = self._code_expires_in(minutes=5)

        self.user_repository.save(user)
        return token

    def set_new_password(self, reset_token: str, new_password: str) -> User:
        user = self.user_repository.get_by_reset_token(reset_token)
        if not user:
            raise InvalidCodeError("Неверный или просроченный токен сброса")

        if not user.is_reset_token_valid(reset_token):
            raise InvalidCodeError("Неверный или просроченный токен сброса")

        user.set_password(hash_password(new_password))
        user.clear_code("reset")
        self.user_repository.save(user)
        return user

    def _get_user_by_email(self, email: str) -> User:
        user = self.user_repository.get_by_email(email)
        if not user:
            raise UserNotFoundError("Пользователь не найден")
        return user

    def _get_user_by_id(self, id: int) -> User:
        user = self.user_repository.get_by_id(id)
        if not user:
            raise UserNotFoundError("Пользователь не найден")
        return user

    def _code_expires_in(self, minutes=15):
        from datetime import datetime, timedelta
        return datetime.utcnow() + timedelta(minutes=minutes)