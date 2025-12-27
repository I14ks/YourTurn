import json
from app.extensions import db
from app.adapters.orm.models import UserORM

# --- Тестовые данные ---
TEST_USER = {
    "email": "test@example.com",
    "password": "StrongPassword123"
}


def test_register_success(client):
    """
    Тест: Успешная регистрация пользователя.
    """
    # 1. Отправляем запрос на регистрацию
    response = client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')
    data = response.get_json()

    # 2. Проверяем ответ
    assert response.status_code == 201
    assert data['message'] == "Пользователь зарегистрирован. Код отправлен на почту."
    assert 'access_token' in data
    assert 'refresh_token' in data

    # 3. Проверяем, что email был "отправлен" (MOCK)
    assert len(client.mock_emailer.sent_emails) == 1
    assert client.mock_emailer.sent_emails[0]['type'] == 'confirmation'
    assert client.mock_emailer.sent_emails[0]['email'] == TEST_USER['email']

    # 4. Проверяем состояние базы данных
    with client.application.app_context():
        user_orm = UserORM.query.filter_by(email=TEST_USER['email']).first()
        assert user_orm is not None
        assert user_orm.email_confirmed is False
        assert user_orm.role == 'guest'
        assert user_orm.confirmation_code is not None


def test_register_user_already_exists(client):
    """
    Тест: Попытка регистрации с уже существующим email.
    """
    # 1. Сначала регистрируем пользователя
    client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')

    # 2. Пытаемся зарегистрировать его снова
    response = client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')
    data = response.get_json()

    # 3. Проверяем ответ (409 Conflict)
    assert response.status_code == 409
    assert data['message'] == "Email уже зарегистрирован"


def test_register_weak_password(client):
    """
    Тест: Попытка регистрации со слабым паролем.
    """
    response = client.post('/auth/register', data=json.dumps({
        "email": "weak@pass.com",
        "password": "123"  # Меньше 8 символов
    }), content_type='application/json')
    data = response.get_json()

    # 3. Проверяем ответ (400 Bad Request)
    assert response.status_code == 400
    assert data['message'] == "Пароль должен быть не менее 8 символов"


def test_login_success(client):
    """
    Тест: Успешный вход в систему.
    """
    # 1. Регистрируем пользователя
    client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')

    # 2. Подтверждаем email вручную (т.к. мы не можем получить код из email)
    with client.application.app_context():
        user_orm = UserORM.query.filter_by(email=TEST_USER['email']).first()
        assert user_orm is not None
        user_orm.email_confirmed = True
        user_orm.role = 'user'
        db.session.commit()

    # 3. Логинимся
    response = client.post('/auth/login', data=json.dumps(TEST_USER), content_type='application/json')
    data = response.get_json()

    # 4. Проверяем ответ
    assert response.status_code == 200
    assert 'access_token' in data
    assert 'refresh_token' in data


def test_login_unconfirmed_email(client):
    """
    Тест: Попытка входа с неподтвержденным email.
    """
    # 1. Регистрируем (но не подтверждаем)
    client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')

    # 2. Пытаемся залогиниться
    response = client.post('/auth/login', data=json.dumps(TEST_USER), content_type='application/json')
    data = response.get_json()

    # 3. Проверяем ответ (401 Unauthorized)
    assert response.status_code == 401
    assert data['message'] == "Email не подтвержден"


def test_login_wrong_password(client):
    """
    Тест: Попытка входа с неверным паролем.
    """
    # 1. Регистрируем и подтверждаем
    client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')
    with client.application.app_context():
        user_orm = UserORM.query.filter_by(email=TEST_USER['email']).first()
        user_orm.email_confirmed = True
        user_orm.role = 'user'
        db.session.commit()

    # 2. Пытаемся залогиниться с неверным паролем
    response = client.post('/auth/login', data=json.dumps({
        "email": TEST_USER['email'],
        "password": "WrongPassword"
    }), content_type='application/json')
    data = response.get_json()

    # 3. Проверяем ответ (401 Unauthorized)
    assert response.status_code == 401
    assert data['message'] == "Неверные учетные данные"


def test_email_confirmation_success(client):
    """
    Тест: Успешное подтверждение email.
    """
    # 1. Регистрируемся и получаем токены
    reg_response = client.post('/auth/register', data=json.dumps(TEST_USER), content_type='application/json')
    access_token = reg_response.get_json()['access_token']

    # 2. Получаем код подтверждения из БД (симулируем получение из email)
    with client.application.app_context():
        user_orm = UserORM.query.filter_by(email=TEST_USER['email']).first()
        assert user_orm is not None
        code = user_orm.confirmation_code
        assert user_orm.email_confirmed is False
        assert user_orm.role == 'guest'

    # 3. Отправляем запрос на подтверждение
    headers = {
        'Authorization': f'Bearer {access_token}',
        'Content-Type': 'application/json'
    }
    response = client.post('/auth/confirm-email', data=json.dumps({"code": code}), headers=headers)
    data = response.get_json()

    # 4. Проверяем ответ
    assert response.status_code == 200
    assert data['message'] == "Email успешно подтвержден"

    # 5. Проверяем состояние БД
    with client.application.app_context():
        user_orm_confirmed = UserORM.query.filter_by(email=TEST_USER['email']).first()
        assert user_orm_confirmed.email_confirmed is True
        assert user_orm_confirmed.role == 'user'  # Роль должна смениться
        assert user_orm_confirmed.confirmation_code is None  # Код должен быть очищен
