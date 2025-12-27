from dataclasses import dataclass
from typing import Optional
from datetime import datetime


@dataclass
class User:
    # Добавляем id, он будет устанавливаться репозиторием
    id: Optional[int]
    email: str
    password_hash: str
    first_name: str
    last_name: str
    avatar_file: str
    email_confirmed: bool = False
    role: str = "guest"

    # ИЗМЕНЕНО: Добавлены поля профиля
    about_me: Optional[str] = None
    phone: Optional[str] = None
    date_of_birth: Optional[datetime] = None
    photo_url_1: Optional[str] = None
    photo_url_2: Optional[str] = None

    # Поля аутентификации
    confirmation_code: Optional[str] = None
    confirmation_code_expires: Optional[datetime] = None
    reset_code: Optional[str] = None
    reset_code_expires: Optional[datetime] = None
    reset_token: Optional[str] = None
    reset_token_expires: Optional[datetime] = None

    def set_password(self, password_hash: str):
        self.password_hash = password_hash

    def is_code_valid(self, code: str, code_type: str) -> bool:
        now = datetime.utcnow()
        if code_type == "confirmation":
            return (
                    self.confirmation_code == code
                    and self.confirmation_code_expires is not None
                    and self.confirmation_code_expires > now
            )
        elif code_type == "reset":
            return (
                    self.reset_code == code
                    and self.reset_code_expires is not None
                    and self.reset_code_expires > now
            )
        return False

    def is_reset_token_valid(self, token: str) -> bool:
        now = datetime.utcnow()
        return (
                self.reset_token == token
                and self.reset_token_expires is not None
                and self.reset_token_expires > now
        )

    def clear_code(self, code_type: str):
        if code_type == "confirmation":
            self.confirmation_code = None
            self.confirmation_code_expires = None
        elif code_type == "reset":
            self.reset_code = None
            self.reset_code_expires = None
            self.reset_token = None
            self.reset_token_expires = None