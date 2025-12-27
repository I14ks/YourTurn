from flask import request
# ... existing code ...
from flask_restx import Namespace, Resource
from flask_jwt_extended import jwt_required, get_jwt_identity
# Neo4j
from app.adapters.graph.repositories import MatchingRepository
# ... existing code ...
from app.domain.matching.services import MatchingService
from app.domain.matching.exceptions import NoCandidatesLeftError
# SQL (для инъекции в MatchingService)
# ... existing code ...
from app.adapters.orm.repositories import ChatRepository, MessageRepository, UserSQLAlchemyRepo  # <-- ДОБАВЛЕНО
from app.domain.chat.services import ChatService
import logging
# 💎 ИЗМЕНЕНО: Импортируем экземпляр драйвера
from app.extensions import neo4j_driver

# --- ГИБРИДНАЯ ИНИЦИАЛИЗАЦИЯ ---
# 1. Neo4j
# 💎 ИЗМЕНЕНО: Внедряем экземпляр neo4j_driver в конструктор
matching_repo = MatchingRepository(neo4j_driver)

# 2. SQL
chat_repo = ChatRepository()
message_repo = MessageRepository()
user_repo = UserSQLAlchemyRepo()  # <-- ИНИЦИАЛИЗАЦИЯ USER REPO
chat_service = ChatService(chat_repo, message_repo)

# 3. Matching Service (Neo4j) получает Chat Service (SQL) и User Repo (SQL)
# ... existing code ...
matching_service = MatchingService(matching_repo, chat_service, user_repo)  # <-- ВНЕДРЯЕМ USER REPO


def init_matching_routes(api, schemas):
    # ... existing code ...
    matching_ns = schemas['matching_ns']
    models = schemas['models']

    @matching_ns.route('/next_pair')
    # ... existing code ...
    class NextPairResource(Resource):
        @jwt_required()
        @matching_ns.doc(security='Bearer')
        # ... existing code ...
        @matching_ns.marshal_with(models['next_pair_response'])
        def get(self):
            """Получает следующую пару кандидатов для бинарного выбора (Гибрид Neo4j+SQL)."""

            # 🐞✅ ИСПРАВЛЕНИЕ БАГА:
            # get_jwt_identity() возвращает str.
            # Нам нужен int для сравнения ID в Neo4j (c.id <> v.id).
            try:
                voter_id = int(get_jwt_identity())
            except (ValueError, TypeError):
                return {'message': 'Невалидный ID пользователя в токене.'}, 401

            try:
                candidate_A, candidate_B = matching_service.get_next_pair(voter_id)
                # ... existing code ...
                return {
                    'candidate_A': candidate_A,
                    'candidate_B': candidate_B
                    # ... existing code ...
                }, 200

            except NoCandidatesLeftError as e:
                return {'message': str(e)}, 404
            # ... existing code ...
            except Exception as e:
                logging.error(f"Ошибка при получении пары для {voter_id}: {e}", exc_info=True)
                return {'message': 'Внутренняя ошибка сервера'}, 500

    @matching_ns.route('/choice')
    # ... existing code ...
    class ChoiceResource(Resource):
        @jwt_required()
        @matching_ns.doc(security='Bearer')
        # ... existing code ...
        @matching_ns.expect(models['make_choice_request'], validate=True)
        @matching_ns.response(201, 'Матч создан', models['match_response'])
        @matching_ns.response(200, 'Выбор учтен, матч не создан', models['message'])
        # ... existing code ...
        def post(self):
            """
            Регистрирует бинарный выбор (Winner vs Loser) (Neo4j).
# ... existing code ...
            Если матч достигнут, создает чат (SQL).
            """
            data = api.payload

            try:
                # 🐞✅ ИСПРАВЛЕНИЕ БАГА: Приводим ID из JWT к int
                voter_id = int(get_jwt_identity())
                # ... existing code ...
                winner_id = int(data['winner_id'])
                loser_id = int(data['loser_id'])
            except (ValueError, TypeError):
                # ... existing code ...
                return {'message': 'ID пользователей должны быть целыми числами.'}, 400

            if voter_id == winner_id or voter_id == loser_id or winner_id == loser_id:
                return {'message': 'ID пользователей (voter, winner, loser) должны быть уникальны.'}, 400
            # ... existing code ...

            try:
                # new_match = {'chat_id': 123, 'message': '...'} или None
                new_match = matching_service.make_choice(voter_id, winner_id, loser_id)
                # ... existing code ...

                if new_match:
                    # 201 Created - создан новый матч И чат
                    return new_match, 201
                # ... existing code ...
                else:
                    # 200 OK - выбор учтен
                    return {'message': 'Выбор учтен. Матч не создан.'}, 200

            except Exception as e:
                # ... existing code ...
                logging.error(f"Ошибка Neo4j при регистрации выбора: {e}", exc_info=True)
                return {'message': 'Внутренняя ошибка сервера'}, 500