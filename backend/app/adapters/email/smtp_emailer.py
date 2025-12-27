from flask_mail import Mail, Message
from threading import Thread
from flask import current_app

class SMTPEmailer:
    def __init__(self, mail: Mail):
        self.mail = mail

    def _send_async(self, app, msg):
        with app.app_context():
            try:
                self.mail.send(msg)
                app.logger.info(f"Email отправлен: {msg.recipients}")
            except Exception as e:
                app.logger.error(f"Ошибка отправки email: {e}")

    def send_confirmation_email(self, email: str, code: str):
        self._send_email(
            subject="Подтвердите ваш Email",
            recipients=[email],
            text_body=f"Ваш код подтверждения: {code}",
            html_body=f"<h3>Ваш код подтверждения: <strong>{code}</strong></h3>"
        )

    def send_password_reset_email(self, email: str, code: str):
        self._send_email(
            subject="Код для сброса пароля",
            recipients=[email],
            text_body=f"Ваш код для сброса пароля: {code}",
            html_body=f"<h3>Ваш код для сброса пароля: <strong>{code}</strong></h3>"
        )

    def _send_email(self, subject, recipients, text_body, html_body):
        app = current_app._get_current_object()
        msg = Message(
            subject=subject,
            sender=app.config['MAIL_DEFAULT_SENDER'],
            recipients=recipients
        )
        msg.body = text_body
        msg.html = html_body
        Thread(target=self._send_async, args=(app, msg)).start()