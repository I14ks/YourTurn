from flask_restx import fields


def init_schemas(api):
    """
    Инициализирует и возвращает все пространства имен (namespaces)
    и модели данных (DTOs) для API.
    """

    # --- Пространства имен ---
    auth_ns = api.namespace('auth', description='Операции аутентификации')
    password_ns = api.namespace('password', description='Операции по сбросу пароля')
    # ДОБАВЛЕНО:
    matching_ns = api.namespace('matching', description='Операции, связанные с выбором и матчами (Neo4j)')
    chat_ns = api.namespace('chat', description='Операции с чатами и сообщениями (SQL)')

    # --- Общие модели ---
    message_model = api.model('Message', {
        'message': fields.String(description='Сообщение о результате операции'),
    })

    # --- Модели 'auth' (Из твоего кода) ---
    register_model = auth_ns.model('Register', {
        'email': fields.String(required=True, description='Email пользователя', example='user@example.com'),
        'password': fields.String(required=True, description='Пароль (минимум 8 символов)', example='StrongP@ss123'),
        # --- ИЗМЕНЕНО: Добавлены поля профиля ---
        'first_name': fields.String(required=True, description='Имя*', example='Иван'),
        'last_name': fields.String(required=True, description='Фамилия*', example='Иванов'),
        'avatar_file': fields.String(required=True, description='URL-адрес аватара (100%)*', example='http://example.com/avatar.png'),
        'about_me': fields.String(description='О себе', example='Люблю прогулки и программирование.'),
        'phone': fields.String(description='Телефон (опционально, уникальный)', example='+79001234567'),
        'date_of_birth': fields.String(description='Дата рождения (опционально, формат YYYY-MM-DD)', example='2000-01-30'),
        'photo_url_1': fields.String(description='URL-адрес доп. фото 1 (опционально)', example='http://example.com/photo1.png'),
        'photo_url_2': fields.String(description='URL-адрес доп. фото 2 (опционально)', example='http://example.com/photo2.png'),
    })
    login_model = auth_ns.model('Login', {
        # ... (существующие модели) ...
        'email': fields.String(required=True, description='Email пользователя', example='user@example.com'),
        'password': fields.String(required=True, description='Пароль', example='StrongP@ss123'),
    })
    token_model = auth_ns.model('Token', {
        # ... (существующие модели) ...
        'access_token': fields.String(description='Access Token (живет недолго)'),
        'refresh_token': fields.String(description='Refresh Token (живет долго)'),
    })
    register_response_model = auth_ns.model('RegisterResponse', {
        # ... (существующие модели) ...
        'message': fields.String(description='Сообщение о результате операции'),
        'access_token': fields.String(description='Access Token (для подтверждения email)'),
        'refresh_token': fields.String(description='Refresh Token'),
    })
    access_token_model = auth_ns.model('AccessToken', {
        # ... (существующие модели) ...
        'access_token': fields.String(description='Новый Access Token'),
    })
    email_confirm_model = auth_ns.model('EmailConfirm', {
        # ... (существующие модели) ...
        'code': fields.String(required=True, description='6-значный код подтверждения', example='123456'),
    })

    # --- Модели 'password' (Из твоего кода) ---
    password_reset_request_model = password_ns.model('PasswordResetRequest', {
        # ... (существующие модели) ...
        'email': fields.String(required=True, description='Email пользователя', example='user@example.com'),
    })
    password_verify_code_model = password_ns.model('PasswordVerifyCode', {
        # ... (существующие модели) ...
        'email': fields.String(required=True, description='Email пользователя', example='user@example.com'),
        'code': fields.String(required=True, description='6-значный код сброса', example='654321'),
    })
    reset_token_response_model = password_ns.model('ResetTokenResponse', {
        # ... (существующие модели) ...
        'reset_token': fields.String(description='Временный токен для установки нового пароля (живет 5 мин)'),
    })
    password_set_new_model = password_ns.model('PasswordSetNew', {
        # ... (существующие модели) ...
        'reset_token': fields.String(required=True, description='Временный токен, полученный на шаге /verify-code'),
        'new_password': fields.String(required=True, description='Новый пароль (минимум 8 символов)',
                                      example='NewStrongP@ss123'),
    })

    # --- ИЗМЕНЕНО: Модели 'matching' ---
    candidate_profile_schema = matching_ns.model('CandidateProfile', {
        'user_id': fields.Integer(required=True, description='ID кандидата'),
        'first_name': fields.String(required=True, description='Имя кандидата'),
        'last_name': fields.String(required=True, description='Фамилия кандидата'),
        'age': fields.Integer(description='Возраст (рассчитан)'),
        'about_me': fields.String(description='О себе'),
        'avatar_file': fields.String(description='URL аватара'),
        'photo_url_1': fields.String(description='URL доп. фото 1'),
        'photo_url_2': fields.String(description='URL доп. фото 2'),
    })
    next_pair_response_schema = matching_ns.model('NextPairResponse', {
        'candidate_A': fields.Nested(candidate_profile_schema, description='Первый кандидат для выбора'),
        'candidate_B': fields.Nested(candidate_profile_schema, description='Второй кандидат для выбора')
    })
    make_choice_request_schema = matching_ns.model('MakeChoiceRequest', {
        'winner_id': fields.Integer(required=True, description='ID пользователя, который был выбран (Winner)'),
        'loser_id': fields.Integer(required=True, description='ID пользователя, который был отклонен (Loser)')
    })
    match_response_schema = matching_ns.model('MatchResponse', {
        'chat_id': fields.Integer(description='ID нового чата (если создан)'),
        'message': fields.String(description='Сообщение о результате')
    })

    # --- ДОБАВЛЕНО: Модели 'chat' ---
    message_input_schema = chat_ns.model('MessageInput', {
        'content': fields.String(required=True, description='Текст сообщения')
    })
    message_output_schema = chat_ns.model('MessageOutput', {
        'id': fields.Integer(description='ID сообщения'),
        'sender_id': fields.Integer(description='ID отправителя'),
        'content': fields.String(description='Текст сообщения'),
        'timestamp': fields.DateTime(description='Время отправки')
    })
    chat_schema = chat_ns.model('Chat', {
        'id': fields.Integer(description='ID чата'),
        'user_A_id': fields.Integer(description='ID первого участника'),
        'user_B_id': fields.Integer(description='ID второго участника'),
        'created_at': fields.DateTime(description='Время создания чата')
    })

    # Возвращаем словарь со всеми созданными объектами
    return {
        'auth_ns': auth_ns,
        'password_ns': password_ns,
        'matching_ns': matching_ns,  # <-- Добавлено
        'chat_ns': chat_ns,  # <-- Добавлено
        'models': {
            'message': message_model,
            'register': register_model,
            'register_response': register_response_model,
            'login': login_model,
            'token': token_model,
            'access_token': access_token_model,
            'email_confirm': email_confirm_model,
            'password_reset_request': password_reset_request_model,
            'password_verify_code': password_verify_code_model,
            'reset_token_response': reset_token_response_model,
            'password_set_new': password_set_new_model,

            # ДОБАВЛЕНО:
            'candidate_profile': candidate_profile_schema,
            'next_pair_response': next_pair_response_schema,
            'make_choice_request': make_choice_request_schema,
            'match_response': match_response_schema,

            # ДОБАВЛЕНО:
            'message_input': message_input_schema,
            'message_output': message_output_schema,
            'chat': chat_schema
        }
    }