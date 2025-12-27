import os
import uuid

from flask import request
from flask_restx import Resource
from flask_jwt_extended import (
    create_access_token, create_refresh_token,
    jwt_required, get_jwt_identity
)
from werkzeug.utils import secure_filename

from app import Config
from app.domain.user.exceptions import (
    UserAlreadyExistsError, UserNotFoundError,
    EmailNotConfirmedError, InvalidCodeError,
    InvalidCredentialsError
)
import logging
from datetime import datetime  # <-- ДОБАВЛЕНО



def init_auth_routes(api, user_service, schemas):
    auth_ns = schemas['auth_ns']
    models = schemas['models']

    @auth_ns.route('/register')
    class Register(Resource):
        @auth_ns.doc(security=None)
        # @auth_ns.expect(models['register'], validate=True)
        # ИЗМЕНЕНО: Используем новую модель ответа
        @auth_ns.marshal_with(models['register_response'], code=201)
        @auth_ns.response(400, 'Невалидные данные', models['message'])
        @auth_ns.response(409, 'Email, телефон или пользователь уже существует', models['message'])
        def post(self):
            """Регистрация нового пользователя (сразу выдает токены)"""
            # --- Получаем все поля из формы (form) ---
            email = request.form.get('email')
            password = request.form.get('password')
            first_name = request.form.get('first_name')
            last_name = request.form.get('last_name')
            about_me = request.form.get('about_me')
            phone = request.form.get('phone')
            date_of_birth_str = request.form.get('date_of_birth')
            photo_url_1 = request.form.get('photo_url_1')
            photo_url_2 = request.form.get('photo_url_2')

            if len(password) < 8:
                return {"message": "Пароль должен быть не менее 8 символов"}, 400

            avatar_file_req = request.files.get('avatar')
            avatar_file = None  # Инициализируем переменную для URL аватара
            if avatar_file_req and avatar_file_req.filename != '':
                # Проверяем расширение файла (пример)
                allowed_extensions = {'png', 'jpg', 'jpeg', 'gif'}
                if '.' not in avatar_file_req.filename or \
                        avatar_file_req.filename.rsplit('.', 1)[1].lower() not in allowed_extensions:
                    return {"message": "Неподдерживаемый формат файла аватара"}, 400

                # Сохраняем файл
                filename = secure_filename(avatar_file_req.filename)
                # Генерируйте уникальное имя, чтобы избежать конфликта (например, используя UUID)
                unique_filename = f"{uuid.uuid4().hex}_{filename}"
                filepath = os.path.join(Config.MEDIA_USER, unique_filename)  # Используем путь из конфигурации

                # Создаем папку, если её нет
                os.makedirs(os.path.dirname(filepath), exist_ok=True)

                avatar_file_req.save(filepath)
                # Формируем URL, который будем передавать в сервис
                avatar_file = f"/{Config.MEDIA_USER}/{unique_filename}"
                logging.info(f"Аватар сохранен как {avatar_file}")
            else:
                # Если файл не предоставлен, используем дефолтный аватар
                avatar_file = f"/{Config.MEDIA_USER}/default_avatar.png"  # Убедитесь, что такой файл существует
                logging.info("Используется дефолтный аватар.")

            # Парсим дату
            date_of_birth = None
            if date_of_birth_str:
                try:
                    date_of_birth = datetime.strptime(date_of_birth_str, '%Y-%m-%d')
                except ValueError:
                    return {"message": "Неверный формат даты. Ожидается YYYY-MM-DD"}, 400

            # --- КОНЕЦ ИЗМЕНЕНИЙ ---

            try:
                # ИЗМЕНЕНО: Передаем все поля в сервис
                user = user_service.register_user(
                    email=email,
                    password=password,
                    first_name=first_name,
                    last_name=last_name,
                    avatar_file=avatar_file,
                    about_me=about_me,
                    phone=phone,
                    date_of_birth=date_of_birth,
                    photo_url_1=photo_url_1,
                    photo_url_2=photo_url_2
                )

                # ИЗМЕНЕНО: Сразу создаем токены
                access_token = create_access_token(identity=str(user.id))
                refresh_token = create_refresh_token(identity=str(user.id))

                logging.info(f"Пользователь {email} (ID: {user.id}) зарегистрирован.")

                # ИЗМЕНЕНО: Возвращаем токены и сообщение
                return {
                    "message": "Пользователь зарегистрирован. Код отправлен на почту.",
                    "access_token": access_token,
                    "refresh_token": refresh_token
                }, 201
            except UserAlreadyExistsError as e:
                # Ошибка (email, phone) приходит из сервиса
                return {"message": str(e)}, 409
            except Exception as e:
                logging.error(f"Ошибка регистрации {email}: {e}")
                print(e)
                return {"message": "Ошибка сервера при регистрации"}, 500

    @auth_ns.route('/confirm-email')
    class ConfirmEmail(Resource):
        # ИЗМЕНЕНО: Эндпоинт теперь требует аутентификации
        @auth_ns.doc(security='jsonWebToken')
        @auth_ns.expect(models['email_confirm'], validate=True)
        @auth_ns.marshal_with(models['message'])
        @auth_ns.response(400, 'Неверный/просроченный код', models['message'])
        @auth_ns.response(401, 'Невалидный токен')
        @auth_ns.response(404, 'Пользователь не найден', models['message'])
        # ИЗМЕНЕНО: Добавляем @jwt_required
        @jwt_required()
        def post(self):
            """Подтверждение email (требует JWT, принимает только код)"""
            data = api.payload
            # ИЗМЕНЕНО: Получаем ID из токена
            # ИСПРАВЛЕНИЕ: ID из JWT - это str, приводим к int
            current_user_id = int(get_jwt_identity())

            try:
                # ИЗМЕНЕНО: Передаем user_id и код
                user_service.confirm_email(current_user_id, data['code'])
                logging.info(f"Email для user_id {current_user_id} подтвержден.")
                return {"message": "Email успешно подтвержден"}, 200
            except (UserNotFoundError, InvalidCodeError) as e:
                return {"message": str(e)}, 400
            except Exception as e:
                logging.error(f"Ошибка подтверждения email для user_id {current_user_id}: {e}")
                return {"message": "Ошибка сервера"}, 500

    @auth_ns.route('/login')
    class Login(Resource):
        @auth_ns.doc(security=None)
        @auth_ns.expect(models['login'], validate=True)
        @auth_ns.marshal_with(models['token'])
        @auth_ns.response(401, 'Неверные учетные данные или email не подтвержден', models['message'])
        def post(self):
            """Авторизация и получение JWT токенов (Access и Refresh)"""
            data = api.payload
            try:
                user = user_service.authenticate(data['email'], data['password'])

                # ИЗМЕНЕНО: Используем user.id вместо user.email
                access_token = create_access_token(identity=str(user.id))
                refresh_token = create_refresh_token(identity=str(user.id))

                logging.info(f"Пользователь {user.email} (ID: {user.id}) вошел в систему.")
                return {'access_token': access_token, 'refresh_token': refresh_token}, 200

            except (InvalidCredentialsError, EmailNotConfirmedError) as e:
                logging.warning(f"Неудачный вход для {data['email']}: {e}")
                return {"message": str(e)}, 401
            except Exception as e:
                logging.error(f"Ошибка входа {data['email']}: {e}")
                return {"message": "Ошибка сервера"}, 500

    @auth_ns.route('/refresh')
    class Refresh(Resource):
        @auth_ns.doc(security='jsonWebToken')
        @jwt_required(refresh=True)
        @auth_ns.marshal_with(models['access_token'])
        @auth_ns.response(401, 'Невалидный refresh токен')
        def post(self):
            """Обновление access токена с помощью refresh токена"""
            identity = get_jwt_identity()
            access_token = create_access_token(identity=identity)
            logging.info(f"Токен обновлен для {identity}.")
            return {'access_token': access_token}, 200