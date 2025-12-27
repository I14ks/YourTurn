from app.shared.exceptions import AppException

class NoCandidatesLeftError(AppException):
    """Исключение, вызываемое, когда для пользователя не осталось подходящих кандидатов для выбора."""
    status_code = 404
    message = "Недостаточно кандидатов для формирования пары выбора."
