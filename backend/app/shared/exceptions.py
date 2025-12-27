class AppException(Exception):
    status_code = 500

class BadRequest(AppException):
    status_code = 400

class ConflictError(AppException):
    status_code = 409