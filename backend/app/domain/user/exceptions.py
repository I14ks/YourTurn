class UserAlreadyExistsError(Exception):
    pass

class InvalidCodeError(Exception):
    pass

class EmailNotConfirmedError(Exception):
    pass

class UserNotFoundError(Exception):
    pass

class InvalidCredentialsError(Exception):
    """Используется при неверном пароле."""
    pass
