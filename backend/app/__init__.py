import logging
from flask import Flask
from flask_restx import Api
from app.config import Config
from app.extensions import db, mail, bcrypt, jwt, neo4j_driver
from app.adapters.email.smtp_emailer import SMTPEmailer
from app.adapters.orm.repositories import UserSQLAlchemyRepo
from app.domain.user.services import UserService
from app.entrypoints.api.schemas import init_schemas
from app.entrypoints.api.auth import init_auth_routes
from app.entrypoints.api.password import init_password_routes
from app.entrypoints.api.matching import init_matching_routes
from app.entrypoints.api.chat import init_chat_routes


def create_app(config_object=Config):
    app = Flask(__name__)
    app.config.from_object(config_object)

    # --- Настройка логирования ---
    logging.basicConfig(level=logging.INFO)
    app.logger.setLevel(logging.INFO)

    # --- Инициализация расширений ---
    db.init_app(app)
    mail.init_app(app)
    bcrypt.init_app(app)
    jwt.init_app(app)

    # --- 💎 ИЗМЕНЕНО: ПОДКЛЮЧЕНИЕ К NEO4J ---
    # Теперь мы вызываем метод .connect() нашего экземпляра
    try:
        neo4j_driver.connect(
            uri=app.config['NEO4J_URI'],
            user=app.config['NEO4J_USER'],
            password=app.config['NEO4J_PASSWORD']
        )
        app.logger.info("✅ Успешное подключение к Neo4j.")
    except Exception as e:
        app.logger.error(f"❌ КРИТИЧЕСКАЯ ОШИБКА: Не удалось подключиться к Neo4j. {e}")
        # raise e

    # --- Настройка API (Flask-RestX) ---
    api = Api(app,
              title='Гибридное API (SQL + Neo4j)',
              version='1.0',
              description='API для демонстрации работы Matching (Neo4j) и Chat (SQL)',
              doc='/doc',
              authorizations={
                  'Bearer': {
                      'type': 'apiKey',
                      'in': 'header',
                      'name': 'Authorization',
                      'description': "JWT (введите 'Bearer [token]')"
                  }
              },
              security='Bearer')

    # --- Инициализация сервисов (DI) ---
    email_service = SMTPEmailer(mail)
    user_repo = UserSQLAlchemyRepo()

    # 💎 ИЗМЕНЕНО: Внедряем экземпляр neo4j_driver в UserService
    user_service = UserService(
        user_repository=user_repo,
        email_service=email_service,
        neo4j_driver_instance=neo4j_driver  # <-- ВНЕДРЕНИЕ
    )

    # --- Инициализация схем и роутов ---
    schemas = init_schemas(api)

    init_auth_routes(api, user_service, schemas)
    init_password_routes(api, user_service, schemas)
    init_matching_routes(api, schemas)  # Сервисы уже созданы в matching.py
    init_chat_routes(api, schemas)  # Сервисы уже созданы в chat.py

    @app.route('/health')
    def health_check():
        # Простая проверка, что приложение работает
        return {"status": "ok"}, 200

    return app