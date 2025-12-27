from app import create_app

app = create_app()

if __name__ == '__main__':
    with app.app_context():
        # Импортируем db из extensions, а не models
        from app.extensions import db

        db.create_all()
        app.logger.info("База данных и таблицы успешно проверены/созданы.")

    app.run(debug=True, host='0.0.0.0', port=5000)
