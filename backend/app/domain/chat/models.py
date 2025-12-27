from dataclasses import dataclass
from datetime import datetime
from typing import Optional

@dataclass
class Chat:
    id: Optional[int]
    user_A_id: int
    user_B_id: int
    created_at: datetime

    def is_participant(self, user_id: int) -> bool:
        """Проверяет, является ли user_id участником чата."""
        return user_id == self.user_A_id or user_id == self.user_B_id

@dataclass
class Message:
    id: Optional[int]
    chat_id: int
    sender_id: int
    content: str
    timestamp: datetime
