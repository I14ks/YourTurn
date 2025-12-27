from flask import request
from flask_restx import Resource
from flask_jwt_extended import jwt_required, get_jwt_identity
from app.adapters.orm.repositories import ChatRepository, MessageRepository
from app.domain.chat.services import ChatService
from app.domain.chat.exceptions import ChatNotFoundError, NotParticipantError
import logging

# Инициализация сервиса (SQL)
chat_repo = ChatRepository()
message_repo = MessageRepository()
chat_service = ChatService(chat_repo, message_repo)


def init_chat_routes(api, schemas):
    """Инициализация маршрутов Chat (SQL) в главном API."""
    chat_ns = schemas['chat_ns']
    models = schemas['models']

    @chat_ns.route('/')
    class ChatList(Resource):
        @jwt_required()
        @chat_ns.doc(security='Bearer')
        @chat_ns.marshal_list_with(models['chat'])
        def get(self):
            """Получить список всех чатов текущего пользователя."""
            user_id = get_jwt_identity()
            try:
                chats = chat_service.get_user_chats(user_id)
                return [chat.__dict__ for chat in chats], 200
            except Exception as e:
                logging.error(f"Ошибка получения чатов для {user_id}: {e}")
                return {"message": "Ошибка сервера"}, 500

    @chat_ns.route('/<int:chat_id>/messages')
    @chat_ns.param('chat_id', 'ID чата')
    class MessageList(Resource):
        @jwt_required()
        @chat_ns.doc(security='Bearer')
        @chat_ns.marshal_list_with(models['message_output'])
        def get(self, chat_id):
            """Получить сообщения для конкретного чата."""
            user_id = get_jwt_identity()
            try:
                # Пагинация (простой пример)
                limit = request.args.get('limit', 50, type=int)
                offset = request.args.get('offset', 0, type=int)

                messages = chat_service.get_messages(chat_id, user_id, limit, offset)
                return [msg.__dict__ for msg in messages], 200
            except ChatNotFoundError as e:
                return {"message": str(e)}, 404
            except NotParticipantError as e:
                return {"message": str(e)}, 403
            except Exception as e:
                logging.error(f"Ошибка получения сообщений {chat_id} для {user_id}: {e}")
                return {"message": "Ошибка сервера"}, 500

        @jwt_required()
        @chat_ns.doc(security='Bearer')
        @chat_ns.expect(models['message_input'], validate=True)
        @chat_ns.marshal_with(models['message_output'], code=201)
        def post(self, chat_id):
            """Отправить сообщение в чат."""
            user_id = get_jwt_identity()
            data = api.payload
            content = data['content']

            try:
                message = chat_service.send_message(chat_id, user_id, content)
                return message.__dict__, 201
            except ChatNotFoundError as e:
                return {"message": str(e)}, 404
            except NotParticipantError as e:
                return {"message": str(e)}, 403
            except Exception as e:
                logging.error(f"Ошибка отправки сообщения в {chat_id} от {user_id}: {e}")
                return {"message": "Ошибка сервера"}, 500
