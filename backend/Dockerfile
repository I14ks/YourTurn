# Используем Python 3.10
FROM python:3.10-slim

# Устанавливаем рабочую директорию
WORKDIR /app

# Копируем файл зависимостей
COPY requirements.txt requirements.txt

# Устанавливаем зависимости
RUN pip install --no-cache-dir -r requirements.txt

# Копируем весь код приложения
COPY . .

# Открываем порт, который будет использовать Gunicorn
EXPOSE 5000

# Команда для запуска приложения (в режиме production)
# Мы запускаем Gunicorn и указываем ему на фабрику приложений
# Gunicorn сам найдет 'create_app' в 'app/__init__.py'
CMD ["gunicorn", "-b", "0.0.0.0:5000", "app:create_app()"]
