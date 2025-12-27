from flask_sqlalchemy import SQLAlchemy
from flask_mail import Mail
from flask_bcrypt import Bcrypt
from flask_jwt_extended import JWTManager
from .adapters.graph.driver import Neo4jDriver  # Импортируем драйвер здесь

# Создаем экземпляры расширений без привязки к app
db = SQLAlchemy()
mail = Mail()
bcrypt = Bcrypt()
jwt = JWTManager()

# Создаем экземпляр драйвера Neo4j (не подключаемся сразу)
neo4j_driver = Neo4jDriver()