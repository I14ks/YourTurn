from typing import List
from app.adapters.orm.repositories import ChatRepository, MessageRepository
from .models import Chat, Message
from .exceptions import ChatNotFoundError, NotParticipantError


class ChatService:
    def __init__(self, chat_repo: ChatRepository, message_repo: MessageRepository):
        self.chat_repo = chat_repo
        self.message_repo = message_repo

    def create_chat(self, user_A_id: int, user_B_id: int) -> Chat:
        """Создает чат в SQL. Вызывается MatchingService при матче."""
        existing_chat = self.chat_repo.find_by_users(user_A_id, user_B_id)
        if existing_chat:
            return existing_chat

        return self.chat_repo.create(user_A_id, user_B_id)

    def get_chat_by_id(self, chat_id: int, user_id: int) -> Chat:
        """Получает чат и проверяет, что пользователь является участником."""
        chat = self.chat_repo.get_by_id(chat_id)
        if not chat:
            raise ChatNotFoundError("Чат не найден.")
        if not chat.is_participant(user_id):
            raise NotParticipantError("Вы не являетесь участником этого чата.")
        return chat

    def get_user_chats(self, user_id: int) -> List[Chat]:
        """Получает все чаты пользователя."""
        return self.chat_repo.get_user_chats(user_id)

    def send_message(self, chat_id: int, sender_id: int, content: str) -> Message:
        """Отправляет сообщение в чат, проверяя права."""
        # Проверяем, что чат существует и sender_id является участником
        chat = self.get_chat_by_id(chat_id, sender_id)

        return self.message_repo.create(chat.id, sender_id, content)

    def get_messages(self, chat_id: int, user_id: int, limit: int = 50, offset: int = 0) -> List[Message]:
        """Получает сообщения из чата, проверяя права."""
        # Проверяем, что чат существует и user_id является участником
        chat = self.get_chat_by_id(chat_id, user_id)

        return self.message_repo.get_by_chat_id(chat.id, limit, offset)
