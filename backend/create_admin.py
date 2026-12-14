import getpass
import mysql.connector
from werkzeug.security import generate_password_hash


def get_connection():
    return mysql.connector.connect(
        host="localhost",
        user="root",
        password="",
        database="ethionet_monitor"
    )


def main():
    print("Create an EthioNet Monitor administrator account")
    username = input("Admin username: ").strip()

    if not username:
        print("Username cannot be empty.")
        return

    password = getpass.getpass("Admin password (minimum 10 characters): ")
    confirm = getpass.getpass("Confirm password: ")

    if len(password) < 10:
        print("Password must contain at least 10 characters.")
        return

    if password != confirm:
        print("Passwords do not match.")
        return

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            CREATE TABLE IF NOT EXISTS admin_users (
                id INT AUTO_INCREMENT PRIMARY KEY,
                username VARCHAR(80) NOT NULL UNIQUE,
                password_hash VARCHAR(255) NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)

        cursor.execute(
            "SELECT id FROM admin_users WHERE username = %s",
            (username,)
        )
        if cursor.fetchone():
            print("That administrator username already exists.")
            return

        password_hash = generate_password_hash(password)
        cursor.execute(
            """
            INSERT INTO admin_users (username, password_hash)
            VALUES (%s, %s)
            """,
            (username, password_hash)
        )
        connection.commit()
        print("Administrator account created successfully.")
        print("You can now sign in at http://127.0.0.1:5000/admin/login")

    except mysql.connector.Error as error:
        if connection and connection.is_connected():
            connection.rollback()
        print("Database error:", error)
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


if __name__ == "__main__":
    main()
