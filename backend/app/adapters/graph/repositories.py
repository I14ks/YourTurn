from neo4j import Record
from typing import List, Optional, Dict, Any, Tuple
import logging
# 💎 ИЗМЕНЕНО: Импортируем класс, а не экземпляр
from app.adapters.graph.driver import Neo4jDriver

# ❌ УДАЛЕНО: from app import neo4j_driver (вызывало цикл)

logger = logging.getLogger(__name__)


class MatchingRepository:
    """Репозиторий для работы с логикой Matching в Neo4j."""

    # 💎 ИЗМЕНЕНО: Принимаем драйвер через конструктор (Dependency Injection)
    def __init__(self, driver: Neo4jDriver):
        self.driver = driver
        logger.info("MatchingRepository инициализирован с Neo4jDriver.")

    # 💎 ИЗМЕНЕНО: _execute_query теперь метод класса
    def _execute_query(self, query: str, parameters: Dict[str, Any] = None) -> List[Record]:
        """Выполняет операцию (чтение или запись) в транзакции."""
        try:
            # Используем self.driver, который был внедрен
            with self.driver.get_session() as session:
                result = session.run(query, parameters)
                return list(result)
        except ConnectionError as e:
            logger.error(f"Neo4j: Драйвер недоступен или нет соединения. {e}")
            raise
        except Exception as e:
            logger.error(f"Neo4j: Ошибка при выполнении запроса: {e}")
            raise ConnectionError(f"Neo4j: Ошибка выполнения запроса. {e}")

    def _ensure_user_node(self, user_id: int):
        # ... (код без изменений, но теперь он вызывает self._execute_query) ...
        query = """
        MERGE (u:User {id: $user_id})
        ON CREATE SET u.is_active = TRUE, u.created_at = datetime()
        """
        self._execute_query(query, {'user_id': user_id})

    def find_candidates_data(self, voter_id: int) -> List[Dict[str, Any]]:
        """
        ИЗМЕНЕНО: Запрос теперь возвращает ТОЛЬКО ID и взаимные очки.
        Вся информация профиля будет получена из SQL.
        """
        self._ensure_user_node(voter_id)

        # 💎 ИЗМЕНЕНО: Запрос упрощен
        query = """
        MATCH (v:User {id: $voter_id})
        MATCH (c:User)
        OPTIONAL MATCH (c)-[r_cv:VOTES]->(v)
        OPTIONAL MATCH (v)-[r_vc:VOTES]->(c)

        WHERE c.id <> v.id 
          AND c.is_active = TRUE
          AND NOT (v)-[:MATCHED]-(c)
          AND (r_vc IS NULL OR r_vc.used IS NULL OR r_vc.used = FALSE)

        // Возвращаем DISTINCT, чтобы гарантировать уникальность кандидатов
        RETURN DISTINCT c.id AS candidate_id, 
               coalesce(r_cv.score, 0.0) AS score_c_to_v,
               coalesce(r_vc.score, 0.0) AS score_v_to_c
        """
        # Мы должны убедиться, что voter_id - это int, а не str.
        # Это будет исправлено на уровне API, но мы можем добавить проверку и здесь
        # для надежности.
        try:
            int_voter_id = int(voter_id)
        except (ValueError, TypeError):
            logger.error(f"Neo4j: find_candidates_data получил не-числовой ID: {voter_id}")
            return []

        return [dict(r) for r in self._execute_query(query, {'voter_id': int_voter_id})]

    def get_mutual_scores(self, user_A_id: int, user_B_id: int) -> Tuple[float, float]:
        # ... (код без изменений, но теперь он вызывает self._execute_query) ...
        query = """
        MATCH (a:User {id: $user_A_id}), (b:User {id: $user_B_id})
        OPTIONAL MATCH (a)-[r_ab:VOTES]->(b)
        OPTIONAL MATCH (b)-[r_ba:VOTES]->(a)
        RETURN coalesce(r_ab.score, 0.0) AS score_a_b, 
               coalesce(r_ba.score, 0.0) AS score_b_a
        """
        result = self._execute_query(query, {'user_A_id': user_A_id, 'user_B_id': user_B_id})
        # ... (остальной код) ...
        if result:
            record = result[0]
            return record['score_a_b'], record['score_b_a']
        return 0.0, 0.0

    def check_match_exists(self, user_A_id: int, user_B_id: int) -> bool:
        # ... (код без изменений, но теперь он вызывает self._execute_query) ...
        query = """
        MATCH (a:User {id: $user_A_id}), (b:User {id: $user_B_id})
        RETURN EXISTS((a)-[:MATCHED]-(b)) AS is_matched
        """
        result = self._execute_query(query, {'user_A_id': user_A_id, 'user_B_id': user_B_id})
        return result[0]['is_matched'] if result else False

    def perform_choice_and_update(self, voter_id: int, winner_id: int, loser_id: int, delta: float) -> Tuple[
        float, float]:
        # ... (код без изменений, но теперь он вызывает self._execute_query) ...
        self._ensure_user_node(voter_id)
        self._ensure_user_node(winner_id)
        self._ensure_user_node(loser_id)

        # 💎 ИСПРАВЛЕНО: Добавлен оператор WITH между MERGE и OPTIONAL MATCH
        query = """
        // 1. Находим всех 3-х пользователей
        MATCH (a:User {id: $voter_id})
        MATCH (b:User {id: $winner_id})
        MATCH (c:User {id: $loser_id})

        // 2. MERGE для A -> Winner (B)
        MERGE (a)-[r_ab:VOTES]->(b)
        ON CREATE SET r_ab.score = $delta, r_ab.created_at = datetime(), r_ab.used = FALSE
        ON MATCH SET r_ab.score = coalesce(r_ab.score, 0.0) + $delta

        // 3. MERGE для A -> Loser (C)
        MERGE (a)-[r_ac:VOTES]->(c)
        ON CREATE SET r_ac.score = -$delta, r_ac.created_at = datetime(), r_ac.used = FALSE
        ON MATCH SET r_ac.score = coalesce(r_ac.score, 0.0) - $delta

        // 4. ИСПРАВЛЕНО: WITH для сохранения переменных перед OPTIONAL MATCH
        WITH a, b, c, r_ab

        // 5. Получаем обратный счет B -> A
        OPTIONAL MATCH (b)-[r_ba:VOTES]->(a)

        // 6. Возвращаем результат
        RETURN r_ab.score AS score_a_b, coalesce(r_ba.score, 0.0) AS score_b_a
        """
        result = self._execute_query(query, {
            'voter_id': voter_id,
            'winner_id': winner_id,
            'loser_id': loser_id,
            'delta': delta
        })

        record = result[0]
        return record['score_a_b'], record['score_b_a']

    def create_match_and_mark_used(self, user_A_id: int, user_B_id: int):
        # ... (код без изменений, но теперь он вызывает self._execute_query) ...
        query = """
        MATCH (a:User {id: $user_A_id}), (b:User {id: $user_B_id})
        MERGE (a)-[m:MATCHED]-(b)
        ON CREATE SET m.created_at = datetime()
        MERGE (a)-[r_ab:VOTES]->(b)
        ON MATCH SET r_ab.used = TRUE
        MERGE (b)-[r_ba:VOTES]->(a)
        ON MATCH SET r_ba.used = TRUE
        """
        self._execute_query(query, {'user_A_id': user_A_id, 'user_B_id': user_B_id})