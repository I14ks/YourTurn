import pytest
from app import create_app
from app.extensions import db
from app.config import Config
from app.adapters.orm.models import UserORM


# Используем мок-класс для почтового сервиса
class MockEmailService:
    def __init__(self):
        self.sent_emails = []

    def send_confirmation_email(self, email: str, code: str):
        print(f"MOCK: Отправка confirmation email {email} с кодом {code}")
        self.sent_emails.append(
            {"type": "confirmation", "email": email, "code": code}
        )

    def send_password_reset_email(self, email: str, code: str):
        print(f"MOCK: Отправка password reset email {email} с кодом {code}")
        self.sent_emails.append(
            {"type": "reset", "email": email, "code": code}
        )

    def clear(self):
        self.sent_emails = []


@pytest.fixture(scope='session')
def test_config():
    """Конфигурация для тестов."""

    class TestConfig(Config):
        TESTING = True
        # Используем базу данных в памяти для тестов
        SQLALCHEMY_DATABASE_URI = 'sqlite:///:memory:'
        # Отключаем CSRF, если он используется
        WTF_CSRF_ENABLED = False
        # Упрощаем хэширование паролей для скорости (не рекомендуется для прода)
        # Но в данном случае мы тестируем логику, а не скорость bcrypt

        # Отключаем логирование, чтобы не засорять вывод тестов
        LOGGING_LEVEL = 'CRITICAL'

    return TestConfig


@pytest.fixture(scope='session')
def app(test_config):
    """Фикстура приложения Flask."""
    _app = create_app(config_object=test_config)

    # Заменяем реальный email_service на мок
    # Это можно сделать до первого запроса, так как user_service
    # инициализируется в create_app

    # В данном проекте DI происходит в create_app, и сервис уже создан.
    # Мы не можем легко подменить его *до* создания.
    # Поэтому мы будем использовать monkeypatch в фикстуре 'client'
    # для патчинга *методов* сервиса.

    with _app.app_context():
        db.create_all()
        yield _app
        db.session.remove()
        db.drop_all()


@pytest.fixture(scope='function')
def client(app, monkeypatch):
    """
    Фикстура HTTP-клиента для тестов API.
    'function' scope - создается заново для каждого теста.
    """

    # Создаем экземпляр нашего мок-сервиса
    mock_emailer = MockEmailService()

    # Патчим методы SMTPEmailer, чтобы они вызывали наш мок
    # Это более надежно, чем пытаться подменить сервис внутри create_app
    monkeypatch.setattr(
        'app.adapters.email.smtp_emailer.SMTPEmailer.send_confirmation_email',
        mock_emailer.send_confirmation_email
    )
    monkeypatch.setattr(
        'app.adapters.email.smtp_emailer.SMTPEmailer.send_password_reset_email',
        mock_emailer.send_password_reset_email
    )

    # Привязываем мок к клиенту, чтобы иметь к нему доступ в тестах
    _client = app.test_client()
    _client.mock_emailer = mock_emailer

    # Очищаем БД перед каждым тестом
    with app.app_context():
        db.session.query(UserORM).delete()
        db.session.commit()

    yield _client

    # Очистка после теста (хотя 'function' scope и так все пересоздаст)
    mock_emailer.clear()
