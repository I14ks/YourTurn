class ChatError(Exception):
    """Базовое исключение для домена чата."""
    pass

class ChatNotFoundError(ChatError):
    """Чат не найден."""
    pass

class NotParticipantError(ChatError):
    """Пользователь не является участником чата."""
    pass
