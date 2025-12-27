from neo4j import GraphDatabase, Driver, Session
from typing import Optional
import logging

logger = logging.getLogger(__name__)


class Neo4jDriver:
    """
    Класс-обертка для управления Neo4j Driver.
    Инициализируется пустым, подключается через .connect()
    """

    def __init__(self):
        self._driver: Optional[Driver] = None
        logger.info("Экземпляр Neo4jDriver создан (пока не подключен).")

    def connect(self, uri: str, user: str, password: str):
        """Инициализирует и проверяет соединение с Neo4j."""
        if self._driver:
            self.close()

        try:
            self._driver = GraphDatabase.driver(uri, auth=(user, password))
            self._driver.verify_connectivity()
            logger.info(f"Neo4j: Успешное подключение к {uri}")
        except Exception as e:
            logger.error(f"Neo4j: Не удалось подключиться к {uri}: {e}")
            self._driver = None
            raise ConnectionError(f"Neo4j: Ошибка подключения. {e}")

    def get_session(self) -> Session:
        """Возвращает новую сессию Neo4j."""
        if not self._driver:
            logger.error("Neo4j: Попытка получить сессию до подключения.")
            raise ConnectionError("Нет активного соединения с Neo4j. Сначала вызовите connect()")

        return self._driver.session()

    def close(self):
        """Закрывает соединение с Neo4j."""
        if self._driver:
            self._driver.close()
            self._driver = None
            logger.info("Neo4j: Соединение закрыто.")