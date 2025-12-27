from flask import request
from flask_restx import Resource
from app.domain.user.exceptions import UserNotFoundError, InvalidCodeError
import logging


def init_password_routes(api, user_service, schemas):
    password_ns = schemas['password_ns']
    models = schemas['models']

    @password_ns.route('/request-reset')
    class RequestPasswordReset(Resource):
        @password_ns.doc(security=None)
        @password_ns.expect(models['password_reset_request'], validate=True)
        @password_ns.marshal_with(models['message'])
        def post(self):
            """Этап 1: Запрос сброса пароля — отправка кода на email"""
            data = api.payload
            email = data.get('email')

            try:
                user_service.request_password_reset(email)
                logging.info(f"Запрошен сброс пароля для {email}.")
                # В целях безопасности всегда возвращаем 200
                return {"message": "Если email существует, код для сброса пароля отправлен на почту"}, 200
            except Exception as e:
                logging.error(f"Ошибка запроса сброса пароля для {email}: {e}")
                return {"message": "Ошибка сервера"}, 500

    # ИЗМЕНЕНО: Старый эндпоинт /confirm-reset удалён

    # ИЗМЕНЕНО: Новый эндпоинт для этапа 2 — проверка кода
    @password_ns.route('/verify-code')
    class VerifyResetCode(Resource):
        @password_ns.doc(security=None)
        @password_ns.expect(models['password_verify_code'], validate=True)
        @password_ns.marshal_with(models['reset_token_response'])
        @password_ns.response(400, 'Неверный или просроченный код', models['message'])
        @password_ns.response(404, 'Пользователь не найден', models['message'])
        def post(self):
            """Этап 2: Проверка кода, полученного по email. Возвращает reset_token."""
            data = api.payload
            try:
                token = user_service.verify_reset_code(data['email'], data['code'])
                logging.info(f"Код сброса для {data['email']} успешно проверен.")
                return {"reset_token": token}, 200
            except UserNotFoundError:
                return {"message": "Пользователь не найден"}, 404
            except InvalidCodeError as e:
                return {"message": str(e)}, 400
            except Exception as e:
                logging.error(f"Ошибка проверки кода для {data['email']}: {e}")
                return {"message": "Ошибка сервера"}, 500

    # ИЗМЕНЕНО: Новый эндпоинт для этапа 3 — установка нового пароля
    @password_ns.route('/set-new-password')
    class SetNewPassword(Resource):
        @password_ns.doc(security=None)
        @password_ns.expect(models['password_set_new'], validate=True)
        @password_ns.marshal_with(models['message'])
        @password_ns.response(400, 'Неверный/просроченный токен или слабый пароль', models['message'])
        def post(self):
            """Этап 3: Установка нового пароля с использованием reset_token."""
            data = api.payload
            reset_token = data.get('reset_token')
            new_password = data.get('new_password')

            if len(new_password) < 8:
                return {"message": "Пароль должен быть не менее 8 символов"}, 400

            try:
                user_service.set_new_password(reset_token, new_password)
                logging.info(f"Пароль по токену {reset_token[:10]}... успешно сброшен.")
                return {"message": "Пароль успешно сброшен"}, 200
            except InvalidCodeError as e:
                return {"message": str(e)}, 400
            except Exception as e:
                logging.error(f"Ошибка установки нового пароля по токену {reset_token[:10]}...: {e}")
                return {"message": "Ошибка сервера"}, 500