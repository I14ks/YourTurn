import random
import math
from typing import List, Tuple, Dict, Any, Optional
import logging
from datetime import datetime, date  # <-- ДОБАВЛЕНО

# Neo4j репозиторий
from app.adapters.graph.repositories import MatchingRepository
# SQL репозиторий для данных профиля
from app.adapters.orm.repositories import UserSQLAlchemyRepo  # <-- ДОБАВЛЕНО
# SQL сервис
from app.domain.chat.services import ChatService
from app.domain.matching.exceptions import NoCandidatesLeftError
from app.domain.user.models import User  # <-- ДОБАВЛЕНО

logger = logging.getLogger(__name__)

# Константы (остаются без изменений)
MATCH_THRESHOLD = 10.0
K1, K2, K3 = 2.0, 1.0, 5.0
K_FACTOR = 5.0
C_FACTOR = 20.0


class MatchingService:
    def __init__(
            self,
            matching_repo: MatchingRepository,
            chat_service: ChatService,
            user_repo: UserSQLAlchemyRepo  # <-- ВНЕДРЕНИЕ SQL РЕПОЗИТОРИЯ USER
    ):
        self.matching_repo = matching_repo
        self.chat_service = chat_service
        self.user_repo = user_repo  # <-- СОХРАНЯЕМ SQL РЕПОЗИТОРИЙ

    # ... (вспомогательные _weighted_random_choice и _calculate_elo_delta без изменений) ...
    def _weighted_random_choice(self, choices: List[Any], weights: List[float]) -> Any:
        # ... (код из предыдущего ответа) ...
        if not weights or sum(weights) <= 0:
            if choices:
                return random.choice(choices)
            raise NoCandidatesLeftError("Невозможно выбрать кандидата: нулевые или отрицательные веса.")
        cumulative_weights = []
        current = 0
        for w in weights:
            current += w
            cumulative_weights.append(current)
        rand_val = random.uniform(0, current)
        for choice, cumulative_weight in zip(choices, cumulative_weights):
            if rand_val < cumulative_weight:
                return choice
        return choices[-1]

    def _calculate_elo_delta(self, score_w: float, score_l: float) -> float:
        # ... (код из предыдущего ответа) ...
        score_diff = score_l - score_w
        try:
            expected_outcome = 1.0 / (1.0 + math.pow(10, score_diff / C_FACTOR))
        except OverflowError:
            expected_outcome = 1.0 if score_w > score_l else 0.0
        delta = K_FACTOR * (1.0 - expected_outcome)
        return delta

    # --- ДОБАВЛЕНЫ ВСПОМОГАТЕЛЬНЫЕ МЕТОДЫ ---

    def _calculate_age(self, born: datetime) -> Optional[int]:
        """Рассчитывает возраст по дате рождения."""
        if not born:
            return None
        today = date.today()
        return today.year - born.year - ((today.month, today.day) < (born.month, born.day))

    def _format_candidate_profile(self, user: User) -> Dict[str, Any]:
        """Форматирует доменную модель User в DTO для API."""
        if not user:
            return None
        return {
            'user_id': user.id,
            'first_name': user.first_name,
            'last_name': user.last_name,
            'about_me': user.about_me,
            'avatar_file': user.avatar_file,
            'photo_url_1': user.photo_url_1,
            'photo_url_2': user.photo_url_2,
            'age': self._calculate_age(user.date_of_birth)
        }

    # ---

    def get_next_pair(self, user_id: int) -> Tuple[Dict[str, Any], Dict[str, Any]]:
        """
        ГИБРИДНАЯ ЛОГИКА:
        1. Находит ID кандидатов и их очки в Neo4j.
        2. Выбирает двух победителей (Python).
        3. Загружает их полные профили из SQL.
        4. Возвращает DTO профилей.
        """

        # 1. Находим всех подходящих кандидатов и их взаимные счета (Neo4j)
        # Теперь candidates_data - это List[Dict{'candidate_id', 'score_c_to_v', 'score_v_to_c'}]
        candidates_data = self.matching_repo.find_candidates_data(user_id)

        if len(candidates_data) < 2:
            raise NoCandidatesLeftError("Недостаточно кандидатов для формирования пары.")

        # 2. Вычисляем приоритет P(A, X) для всех кандидатов
        final_scores = []
        # candidates_map больше не нужен для хранения профилей

        for data in candidates_data:
            candidate_id = data['candidate_id']
            score_x_to_a = data['score_c_to_v']
            score_a_to_x = data['score_v_to_c']
            unseen = 1.0 if score_a_to_x == 0.0 else 0.0
            priority_score = (K1 * score_x_to_a) - (K2 * score_a_to_x) + (K3 * unseen)
            random_boost = 0.5 * random.random()
            final_score = priority_score + random_boost

            final_scores.append((candidate_id, final_score))

        # 3. Выбираем двух кандидатов взвешенным случайным образом
        ids = [item[0] for item in final_scores]
        scores = [item[1] for item in final_scores]
        min_score = min(scores) if scores else 0.0
        positive_weights = [s - min_score + 1.0 for s in scores]

        winner1_id = self._weighted_random_choice(ids, positive_weights)

        ids_2 = []
        weights_2 = []
        for id, weight in zip(ids, positive_weights):
            if id != winner1_id:
                ids_2.append(id)
                weights_2.append(weight)

        if not ids_2:
            raise NoCandidatesLeftError("Ошибка при выборе второго кандидата.")

        winner2_id = self._weighted_random_choice(ids_2, weights_2)

        # 4. ИЗМЕНЕНО: Загружаем полные профили из SQL
        user1 = self.user_repo.get_by_id(winner1_id)
        user2 = self.user_repo.get_by_id(winner2_id)

        if not user1 or not user2:
            logger.error(f"get_next_pair: Не удалось найти профили SQL для ID {winner1_id} или {winner2_id}")
            raise NoCandidatesLeftError("Не удалось загрузить профили кандидатов.")

        # 5. Форматируем DTO для ответа
        candidate_A = self._format_candidate_profile(user1)
        candidate_B = self._format_candidate_profile(user2)

        return candidate_A, candidate_B

    def make_choice(self, voter_id: int, winner_id: int, loser_id: int) -> Optional[Dict[str, Any]]:
        """
        Пользователь делает выбор.
        ГИБРИДНАЯ ЛОГИКА:
        1. Вычисляет Elo-Delta (Python).
        2. Обновляет ребра VOTES в Neo4j (Neo4j).
        3. Проверяет матч (Neo4j).
        4. Если матч:
            a. Создает ребро MATCHED (Neo4j).
            b. Помечает VOTES.used = true (Neo4j).
            c. Создает Чат в SQL (SQL).
        """
        if self.matching_repo.check_match_exists(voter_id, winner_id):
            return None

        # 1. Получаем текущие счета A->B и A->C (Winner/Loser)
        score_a_to_winner, _ = self.matching_repo.get_mutual_scores(voter_id, winner_id)
        score_a_to_loser, _ = self.matching_repo.get_mutual_scores(voter_id, loser_id)

        # 2. Вычисление ELO-подобного сдвига
        delta = self._calculate_elo_delta(score_a_to_winner, score_a_to_loser)

        # 3. Обновление счетов в графе (Neo4j)
        new_score_a_to_winner, score_winner_to_a = self.matching_repo.perform_choice_and_update(
            voter_id, winner_id, loser_id, delta
        )

        # 4. Проверяем матч
        mutual_interest = new_score_a_to_winner + score_winner_to_a

        if mutual_interest >= MATCH_THRESHOLD:
            # 5. МАТЧ!

            # 5a, 5b: Обновляем Neo4j (создаем MATCHED, помечаем VOTES.used)
            self.matching_repo.create_match_and_mark_used(voter_id, winner_id)

            # 5c: Создаем чат в SQL
            try:
                new_chat = self.chat_service.create_chat(voter_id, winner_id)
                logger.info(f"ГИБРИД: Создан чат SQL (ID: {new_chat.id}) для матча Neo4j ({voter_id}, {winner_id})")

                return {
                    'chat_id': new_chat.id,
                    'message': 'Поздравляем! Создан новый матч!'
                }
            except Exception as e:
                # Ошибка: Матч в Neo4j создан, но чат в SQL не создался.
                # Здесь нужна логика компенсации или повторной попытки.
                logger.error(
                    f"КРИТИЧЕСКАЯ ОШИБКА СИНХРОНИЗАЦИИ: Матч Neo4j ({voter_id}, {winner_id}) создан, но не удалось создать чат в SQL: {e}")
                return {
                    'chat_id': None,
                    'message': 'Матч создан, но произошла ошибка при создании чата.'
                }

        # Матча нет
        return None