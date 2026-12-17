import os
import mysql.connector
from functools import wraps
import cloudinary
import cloudinary.uploader
from flask import (
    Flask, jsonify, request, render_template,
    redirect, url_for, session, flash
)
from flask_cors import CORS
from werkzeug.security import (
    check_password_hash,
    generate_password_hash
)

from itsdangerous import (
    URLSafeTimedSerializer,
    BadSignature,
    SignatureExpired
)

from ai_service import (
    classify_complaint,
    evaluate_model,
    evaluate_confusion_matrix,
    evaluate_category_performance,
    training_data
)
from hotspot_service import detect_hotspots


app = Flask(__name__)
# Cloudinary configuration
cloudinary.config(
    cloud_name=os.environ.get("CLOUDINARY_CLOUD_NAME"),
    api_key=os.environ.get("CLOUDINARY_API_KEY"),
    api_secret=os.environ.get("CLOUDINARY_API_SECRET"),
    secure=True
)
app.config["SECRET_KEY"] = os.environ.get(
    "FLASK_SECRET_KEY",
    "development-only-change-this-secret-before-deployment"
)
app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["SESSION_COOKIE_SECURE"] = os.environ.get(
    "COOKIE_SECURE", "false"
).lower() == "true"

# Mobile app can continue submitting reports.
CORS(app)


# ==========================================
# MYSQL DATABASE CONNECTION
# ==========================================


def get_connection():
    db_host = os.getenv("DB_HOST", "localhost")

    connection_config = {
        "host": db_host,
        "user": os.getenv("DB_USER", "root"),
        "password": os.getenv("DB_PASSWORD", ""),
        "database": os.getenv("DB_NAME", "ethionet_monitor"),
        "port": int(os.getenv("DB_PORT", "3306")),
        "connection_timeout": 20,
    }

    # Enable TLS certificate verification for remote databases.
    if db_host not in ("localhost", "127.0.0.1"):
        base_dir = os.path.dirname(os.path.abspath(__file__))

        ssl_ca_path = os.getenv(
            "DB_SSL_CA",
            os.path.join(base_dir, "certs", "isrgrootx1.pem")
        )

        connection_config.update({
            "ssl_ca": ssl_ca_path,
            "ssl_verify_cert": True,
            "ssl_verify_identity": True,
        })

    return mysql.connector.connect(**connection_config)


# ==========================================
# MOBILE USER AUTHENTICATION
# ==========================================

def generate_user_token(user_id):
    serializer = URLSafeTimedSerializer(app.config["SECRET_KEY"])

    return serializer.dumps(
        {"user_id": user_id},
        salt="mobile-user-auth"
    )


def get_authenticated_user():
    authorization = request.headers.get("Authorization", "")

    if not authorization.startswith("Bearer "):
        return None

    token = authorization.split(" ", 1)[1].strip()

    if not token:
        return None

    serializer = URLSafeTimedSerializer(app.config["SECRET_KEY"])

    try:
        data = serializer.loads(
            token,
            salt="mobile-user-auth",
            max_age=7 * 24 * 60 * 60
        )

        return data.get("user_id")

    except (BadSignature, SignatureExpired):
        return None


# ==========================================
# 2. ADMIN AUTHENTICATION
# ==========================================

def admin_required(view_function):
    @wraps(view_function)
    def wrapped(*args, **kwargs):
        if not session.get("admin_id"):
            if request.path.startswith("/api/"):
                return jsonify({
                    "success": False,
                    "message": "Administrator login is required."
                }), 401
            return redirect(url_for("admin_login"))
        return view_function(*args, **kwargs)
    return wrapped


@app.route("/admin/login", methods=["GET", "POST"])
def admin_login():
    if session.get("admin_id"):
        return redirect(url_for("admin_dashboard"))

    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")

        if not username or not password:
            flash("Enter both username and password.", "error")
            return render_template("admin_login.html")

        connection = None
        cursor = None

        try:
            connection = get_connection()
            cursor = connection.cursor(dictionary=True)
            cursor.execute(
                """
                SELECT id, username, password_hash
                FROM admin_users
                WHERE username = %s
                LIMIT 1
                """,
                (username,)
            )
            admin = cursor.fetchone()

            if admin and check_password_hash(
                admin["password_hash"], password
            ):
                session.clear()
                session["admin_id"] = admin["id"]
                session["admin_username"] = admin["username"]
                session.permanent = True
                return redirect(url_for("admin_dashboard"))

            flash("Invalid username or password.", "error")

        except mysql.connector.Error:
            app.logger.exception("Administrator login database error")
            flash(
                "Unable to sign in because of a database error. "
                "Check that the admin_users table exists.",
                "error"
            )
        finally:
            if cursor:
                cursor.close()
            if connection and connection.is_connected():
                connection.close()

    return render_template("admin_login.html")


@app.route("/admin/logout", methods=["POST"])
@admin_required
def admin_logout():
    session.clear()
    flash("You have been logged out.", "success")
    return redirect(url_for("admin_login"))

# ==========================================
# MOBILE USER REGISTRATION
# ==========================================

@app.route("/api/register", methods=["POST"])
def register_user():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "success": False,
            "message": "Invalid request data."
        }), 400

    full_name = str(data.get("full_name", "")).strip()
    email = str(data.get("email", "")).strip().lower()
    password = data.get("password", "")

    if not full_name or not email or not password:
        return jsonify({
            "success": False,
            "message": "All fields are required."
        }), 400

    if len(full_name) > 100:
        return jsonify({
            "success": False,
            "message": "Full name is too long."
        }), 400

    if len(email) > 120 or "@" not in email:
        return jsonify({
            "success": False,
            "message": "Enter a valid email address."
        }), 400

    if not isinstance(password, str) or len(password) < 8:
        return jsonify({
            "success": False,
            "message": "Password must contain at least 8 characters."
        }), 400

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        password_hash = generate_password_hash(password)

        cursor.execute(
            """
            INSERT INTO users
            (full_name, email, password_hash)
            VALUES (%s, %s, %s)
            """,
            (full_name, email, password_hash)
        )

        user_id = cursor.lastrowid
        connection.commit()

        token = generate_user_token(user_id)

        return jsonify({
            "success": True,
            "message": "Registration successful.",
            "token": token,
            "user": {
                "id": user_id,
                "full_name": full_name,
                "email": email
            }
        }), 201

    except mysql.connector.IntegrityError:
        if connection:
            connection.rollback()

        return jsonify({
            "success": False,
            "message": "This email address is already registered."
        }), 409

    except mysql.connector.Error:
        if connection:
            connection.rollback()

        app.logger.exception("User registration database error")

        return jsonify({
            "success": False,
            "message": "Registration failed due to a database error."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()
# ==========================================
# MOBILE USER LOGIN
# ==========================================

@app.route("/api/login", methods=["POST"])
def mobile_login():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "success": False,
            "message": "Invalid request data."
        }), 400

    email = str(data.get("email", "")).strip().lower()
    password = data.get("password", "")

    if not email or not isinstance(password, str) or not password:
        return jsonify({
            "success": False,
            "message": "Email and password are required."
        }), 400

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute(
            """
            SELECT id, full_name, email, password_hash
            FROM users
            WHERE email = %s
            LIMIT 1
            """,
            (email,)
        )

        user = cursor.fetchone()

        if not user or not check_password_hash(
            user["password_hash"], password
        ):
            return jsonify({
                "success": False,
                "message": "Invalid email or password."
            }), 401

        token = generate_user_token(user["id"])

        return jsonify({
            "success": True,
            "message": "Login successful.",
            "token": token,
            "user": {
                "id": user["id"],
                "full_name": user["full_name"],
                "email": user["email"]
            }
        }), 200

    except mysql.connector.Error:
        app.logger.exception("Mobile login database error")

        return jsonify({
            "success": False,
            "message": "Unable to log in due to a database error."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()
# ==========================================
# MOBILE USER PROFILE
# ==========================================

@app.route("/api/profile", methods=["GET"])
def mobile_profile():
    user_id = get_authenticated_user()

    if user_id is None:
        return jsonify({
            "success": False,
            "message": "Authentication required or token expired."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute(
            """
            SELECT
                id,
                full_name,
                email,
                created_at,
                profile_photo_url
            FROM users
            WHERE id = %s
            """,
            (user_id,)
        )

        user = cursor.fetchone()

        if not user:
            return jsonify({
                "success": False,
                "message": "User account not found."
            }), 404

        user["created_at"] = (
            user["created_at"].isoformat()
            if user["created_at"] else None
        )

        return jsonify({
            "success": True,
            "user": user
        }), 200

    except mysql.connector.Error:
        app.logger.exception("User profile database error")

        return jsonify({
            "success": False,
            "message": "Unable to retrieve profile."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()

@app.route("/api/profile/photo", methods=["POST"])
def upload_profile_photo():
    user_id = get_authenticated_user()

    if user_id is None:
        return jsonify({
            "success": False,
            "message": "Authentication required or token expired."
        }), 401

    photo = request.files.get("photo")

    if photo is None or not photo.filename:
        return jsonify({
            "success": False,
            "message": "Please select a profile photo."
        }), 400

    allowed_types = {
        "image/jpeg",
        "image/png",
        "image/webp"
    }

    if photo.mimetype not in allowed_types:
        return jsonify({
            "success": False,
            "message": "Only JPG, PNG, and WebP images are allowed."
        }), 400

    photo.stream.seek(0, 2)
    file_size = photo.stream.tell()
    photo.stream.seek(0)

    if file_size > 5 * 1024 * 1024:
        return jsonify({
            "success": False,
            "message": "Photo size must not exceed 5 MB."
        }), 400

    connection = None
    cursor = None

    try:
        if not all([
            os.environ.get("CLOUDINARY_CLOUD_NAME"),
            os.environ.get("CLOUDINARY_API_KEY"),
            os.environ.get("CLOUDINARY_API_SECRET")
        ]):
            return jsonify({
                "success": False,
                "message": "Photo storage is not configured."
            }), 503

        upload_result = cloudinary.uploader.upload(
            photo,
            folder="ethionet/profile_photos",
            public_id=f"user_{user_id}",
            overwrite=True,
            invalidate=True,
            resource_type="image",
            allowed_formats=["jpg", "jpeg", "png", "webp"],
            transformation=[
                {
                    "width": 512,
                    "height": 512,
                    "crop": "limit",
                    "quality": "auto",
                    "fetch_format": "auto"
                }
            ]
        )

        photo_url = upload_result.get("secure_url")

        if not photo_url:
            raise Exception("Cloudinary did not return an image URL.")

        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            """
            UPDATE users
            SET profile_photo_url = %s
            WHERE id = %s
            """,
            (photo_url, user_id)
        )

        connection.commit()

        return jsonify({
            "success": True,
            "message": "Profile photo updated successfully.",
            "profile_photo_url": photo_url
        }), 200

    except Exception:
        app.logger.exception("Profile photo upload failed")

        if connection:
            connection.rollback()

        return jsonify({
            "success": False,
            "message": "Unable to upload profile photo. Please try again."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()
            
# ==========================================
# MOBILE USER REPORTS
# ==========================================

@app.route("/api/my-reports", methods=["GET"])
def mobile_my_reports():

    user_id = get_authenticated_user()

    if user_id is None:
        return jsonify({
            "success": False,
            "message": "Authentication required or token expired."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute(
            """
            SELECT
                id,
                issue_type,
                description,
                latitude,
                longitude,
                network_type,
                signal_dbm,
                ai_category,
                ai_confidence,
                verified_category,
                ai_review_status,
                reviewed_at,
                status,
                created_at
            FROM network_reports
            WHERE user_id = %s
            ORDER BY created_at DESC
            """,
            (user_id,)
        )

        reports = cursor.fetchall()

        for report in reports:
            # Convert database decimal values to JSON numbers.
            for field in ["latitude", "longitude", "ai_confidence"]:
                if report[field] is not None:
                    report[field] = float(report[field])

            # Convert dates to JSON-compatible strings.
            for field in ["created_at", "reviewed_at"]:
                if report[field] is not None:
                    report[field] = report[field].isoformat()

        return jsonify({
            "success": True,
            "count": len(reports),
            "reports": reports
        }), 200

    except mysql.connector.Error:
        app.logger.exception("My reports database error")

        return jsonify({
            "success": False,
            "message": "Unable to retrieve your reports."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()
            

# ==========================================
# MOBILE NOTIFICATIONS
# ==========================================

@app.route("/api/notifications", methods=["GET"])
def get_notifications():
    user_id = get_authenticated_user()

    if not user_id:
        return jsonify({
            "success": False,
            "message": "Authentication required."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute("""
            SELECT
                id,
                report_id,
                title,
                message,
                notification_type,
                is_read,
                created_at
            FROM notifications
            WHERE user_id = %s
            ORDER BY created_at DESC
            LIMIT 100
        """, (user_id,))

        notifications = cursor.fetchall()

        for item in notifications:
            if item["created_at"]:
                item["created_at"] = item["created_at"].isoformat()

            item["is_read"] = bool(item["is_read"])

        return jsonify({
            "success": True,
            "count": len(notifications),
            "notifications": notifications
        }), 200

    except mysql.connector.Error:
        app.logger.exception("Could not retrieve notifications")
        return jsonify({
            "success": False,
            "message": "Unable to retrieve notifications."
        }), 500

    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


@app.route("/api/notifications/unread-count", methods=["GET"])
def get_unread_notification_count():
    user_id = get_authenticated_user()

    if not user_id:
        return jsonify({
            "success": False,
            "message": "Authentication required."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            SELECT COUNT(*)
            FROM notifications
            WHERE user_id = %s AND is_read = FALSE
        """, (user_id,))

        count = cursor.fetchone()[0]

        return jsonify({
            "success": True,
            "unread_count": count
        }), 200

    except mysql.connector.Error:
        app.logger.exception("Could not retrieve unread count")
        return jsonify({
            "success": False,
            "message": "Unable to retrieve unread count."
        }), 500

    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


@app.route("/api/notifications/<int:notification_id>/read",
           methods=["PUT"])
def mark_notification_as_read(notification_id):
    user_id = get_authenticated_user()

    if not user_id:
        return jsonify({
            "success": False,
            "message": "Authentication required."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            UPDATE notifications
            SET is_read = TRUE
            WHERE id = %s AND user_id = %s
        """, (notification_id, user_id))

        if cursor.rowcount == 0:
            connection.rollback()
            return jsonify({
                "success": False,
                "message": "Notification not found."
            }), 404

        connection.commit()

        return jsonify({
            "success": True,
            "message": "Notification marked as read."
        }), 200

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()

        app.logger.exception("Could not mark notification as read")

        return jsonify({
            "success": False,
            "message": "Unable to update notification."
        }), 500

    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


@app.route("/api/notifications/read-all", methods=["PUT"])
def mark_all_notifications_as_read():
    user_id = get_authenticated_user()

    if not user_id:
        return jsonify({
            "success": False,
            "message": "Authentication required."
        }), 401

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            UPDATE notifications
            SET is_read = TRUE
            WHERE user_id = %s AND is_read = FALSE
        """, (user_id,))

        updated_count = cursor.rowcount
        connection.commit()

        return jsonify({
            "success": True,
            "updated_count": updated_count,
            "message": "All notifications marked as read."
        }), 200

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()

        app.logger.exception("Could not mark all notifications as read")

        return jsonify({
            "success": False,
            "message": "Unable to update notifications."
        }), 500

    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()

@app.route("/api/map-reports", methods=["GET"])
def get_map_reports():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute("""
            SELECT
                id,
                issue_type,
                description,
                latitude,
                longitude,
                network_type,
                signal_dbm,
                status,
                created_at
            FROM network_reports
            WHERE latitude IS NOT NULL
              AND longitude IS NOT NULL
            ORDER BY created_at DESC
        """)

        reports = cursor.fetchall()

        for report in reports:
            report["latitude"] = float(report["latitude"])
            report["longitude"] = float(report["longitude"])

            if report["created_at"] is not None:
                report["created_at"] = report["created_at"].isoformat()

        return jsonify({
            "success": True,
            "count": len(reports),
            "reports": reports
        }), 200

    except mysql.connector.Error:
        app.logger.exception("Map reports database error")
        return jsonify({
            "success": False,
            "message": "Unable to retrieve map reports."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()


# ==========================================
# MOBILE NETWORK QUALITY ANALYTICS
# READ-ONLY AGGREGATED DATA
# ==========================================

@app.route("/api/mobile/analytics", methods=["GET"])
def mobile_network_analytics():
    connection = None
    cursor = None

    try:
        period = request.args.get("period", "daily").lower()

        # Only allow these predefined SQL grouping options.
        if period == "daily":
            date_format = "%Y-%m-%d"
            group_by = "DATE(created_at)"
        elif period == "weekly":
            date_format = "%x-W%v"
            group_by = "YEARWEEK(created_at, 3)"
        elif period == "monthly":
            date_format = "%Y-%m"
            group_by = "DATE_FORMAT(created_at, '%Y-%m')"
        else:
            return jsonify({
                "success": False,
                "message": "Period must be daily, weekly or monthly."
            }), 400

        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        # 1. Overall report statistics
        cursor.execute("""
            SELECT
                COUNT(*) AS total,
                SUM(CASE WHEN status = 'Pending' THEN 1 ELSE 0 END)
                    AS pending,
                SUM(CASE WHEN status = 'In Progress' THEN 1 ELSE 0 END)
                    AS in_progress,
                SUM(CASE WHEN status = 'Resolved' THEN 1 ELSE 0 END)
                    AS resolved
            FROM network_reports
        """)

        summary_row = cursor.fetchone() or {}

        summary = {
            "total": int(summary_row.get("total") or 0),
            "pending": int(summary_row.get("pending") or 0),
            "in_progress": int(summary_row.get("in_progress") or 0),
            "resolved": int(summary_row.get("resolved") or 0)
        }

        # 2. Report trends
        cursor.execute(f"""
            SELECT
                DATE_FORMAT(MIN(created_at), '{date_format}')
                    AS report_date,
                COUNT(*) AS report_count
            FROM network_reports
            GROUP BY {group_by}
            ORDER BY MIN(created_at) ASC
        """)

        trend_rows = cursor.fetchall()

        trends = [
            {
                "date": row["report_date"],
                "count": int(row["report_count"])
            }
            for row in trend_rows
        ]

        # 3. Problem category distribution
        cursor.execute("""
            SELECT
                COALESCE(NULLIF(ai_category, ''), issue_type)
                    AS category,
                COUNT(*) AS report_count
            FROM network_reports
            GROUP BY category
            ORDER BY report_count DESC
        """)

        category_rows = cursor.fetchall()

        categories = [
            {
                "category": row["category"],
                "count": int(row["report_count"])
            }
            for row in category_rows
        ]

        # 4. Network type distribution
        cursor.execute("""
            SELECT
                COALESCE(NULLIF(network_type, ''), 'Unknown')
                    AS network,
                COUNT(*) AS report_count
            FROM network_reports
            GROUP BY network
            ORDER BY report_count DESC
        """)

        network_rows = cursor.fetchall()

        networks = [
            {
                "network": row["network"],
                "count": int(row["report_count"])
            }
            for row in network_rows
        ]

        # 5. Coarse location distribution.
        # Coordinates are rounded to 2 decimal places to avoid
        # exposing exact customer report locations.
        cursor.execute("""
            SELECT
                ROUND(latitude, 2) AS latitude,
                ROUND(longitude, 2) AS longitude,
                COUNT(*) AS report_count
            FROM network_reports
            WHERE latitude IS NOT NULL
              AND longitude IS NOT NULL
            GROUP BY ROUND(latitude, 2), ROUND(longitude, 2)
            ORDER BY report_count DESC
            LIMIT 20
        """)

        location_rows = cursor.fetchall()

        locations = [
            {
                "latitude": float(row["latitude"]),
                "longitude": float(row["longitude"]),
                "count": int(row["report_count"])
            }
            for row in location_rows
        ]

        # 6. AI hotspot summary
        cursor.execute("""
            SELECT id, latitude, longitude, issue_type, ai_category
            FROM network_reports
            WHERE latitude IS NOT NULL
              AND longitude IS NOT NULL
            ORDER BY created_at DESC
        """)

        hotspot_reports = cursor.fetchall()

        hotspot_result = detect_hotspots(
            hotspot_reports,
            radius_km=2,
            min_samples=3
        )

        # Do not expose exact report IDs or exact coordinates here.
        hotspots = []

        for hotspot in hotspot_result.get("hotspots", []):
            center = hotspot.get("center", {})

            hotspots.append({
                "cluster_id": hotspot.get("cluster_id"),
                "report_count": int(
                    hotspot.get("report_count", 0)
                ),
                "latitude": round(
                    float(center.get("latitude", 0)), 2
                ),
                "longitude": round(
                    float(center.get("longitude", 0)), 2
                ),
                "categories": hotspot.get("categories", {})
            })

        # 7. Generate simple data-based insights
        insights = []

        if summary["total"] == 0:
            insights.append(
                "No network reports have been submitted yet."
            )
        else:
            if categories:
                highest_category = categories[0]
                insights.append(
                    f"Most reported problem: "
                    f"{highest_category['category']} "
                    f"({highest_category['count']} reports)."
                )

            if summary["pending"] > 0:
                insights.append(
                    f"{summary['pending']} reports are awaiting review."
                )

            if summary["resolved"] > 0:
                insights.append(
                    f"{summary['resolved']} reports have been resolved."
                )

            if hotspots:
                insights.append(
                    f"{len(hotspots)} AI-detected network hotspot(s) "
                    f"were identified."
                )
            else:
                insights.append(
                    "No significant AI hotspot was detected."
                )

        return jsonify({
            "success": True,
            "period": period,
            "summary": summary,
            "trends": trends,
            "categories": categories,
            "networks": networks,
            "locations": locations,
            "hotspot_count": len(hotspots),
            "hotspots": hotspots,
            "noise_count": int(
                hotspot_result.get("noise_count", 0)
            ),
            "insights": insights
        }), 200

    except Exception:
        app.logger.exception("Mobile analytics failed")

        return jsonify({
            "success": False,
            "message": "Unable to load network analytics."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()


# ==========================================
# MOBILE NETWORK QUALITY PREDICTIONS
# ==========================================

@app.route("/api/mobile/predictions", methods=["GET"])
def mobile_network_predictions():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        # 1. Overall historical report and signal statistics
        cursor.execute("""
            SELECT
                COUNT(*) AS total_reports,
                SUM(
                    CASE WHEN created_at >=
                    DATE_SUB(NOW(), INTERVAL 7 DAY)
                    THEN 1 ELSE 0 END
                ) AS reports_7_days,
                SUM(
                    CASE WHEN created_at >=
                    DATE_SUB(NOW(), INTERVAL 30 DAY)
                    THEN 1 ELSE 0 END
                ) AS reports_30_days,
                AVG(signal_dbm) AS average_signal
            FROM network_reports
        """)

        overall = cursor.fetchone() or {}

        total = int(overall.get("total_reports") or 0)
        recent = int(overall.get("reports_7_days") or 0)
        monthly = int(overall.get("reports_30_days") or 0)

        average_signal = overall.get("average_signal")
        average_signal = (
            float(average_signal)
            if average_signal is not None else None
        )

        # 2. Estimate overall quality from available signal readings.
        if average_signal is None:
            overall_quality = "Insufficient Data"
        elif average_signal >= -85:
            overall_quality = "Good"
        elif average_signal >= -100:
            overall_quality = "Fair"
        else:
            overall_quality = "Poor"

        # 3. Calculate a transparent historical report trend.
        cursor.execute("""
            SELECT
                DATE(created_at) AS report_day,
                COUNT(*) AS report_count
            FROM network_reports
            WHERE created_at >= DATE_SUB(NOW(), INTERVAL 14 DAY)
            GROUP BY DATE(created_at)
            ORDER BY report_day ASC
        """)

        trend_rows = cursor.fetchall()

        trends = [
            {
                "date": row["report_day"].isoformat(),
                "count": int(row["report_count"])
            }
            for row in trend_rows
        ]

        daily_counts = [item["count"] for item in trends]

        first_week = daily_counts[:7]
        second_week = daily_counts[-7:]

        first_average = (
            sum(first_week) / len(first_week)
            if first_week else 0
        )

        second_average = (
            sum(second_week) / len(second_week)
            if second_week else 0
        )

        if second_average > first_average:
            trend_direction = "Increasing"
        elif second_average < first_average:
            trend_direction = "Decreasing"
        else:
            trend_direction = "Stable"

        estimated_next_week = max(
            0,
            round(second_average * 7)
        )

        if first_average > 0 and second_average > first_average:
            estimated_next_week = max(
                0,
                round(
                    second_average * 7
                    + (second_average - first_average) * 7
                )
            )

        # 4. Identify areas with repeated recent complaints.
        # Coordinates are rounded to protect customer privacy.
        cursor.execute("""
            SELECT
                ROUND(latitude, 2) AS latitude,
                ROUND(longitude, 2) AS longitude,
                COUNT(*) AS total_reports,
                SUM(
                    CASE WHEN created_at >=
                    DATE_SUB(NOW(), INTERVAL 7 DAY)
                    THEN 1 ELSE 0 END
                ) AS recent_reports,
                AVG(signal_dbm) AS average_signal
            FROM network_reports
            WHERE latitude IS NOT NULL
              AND longitude IS NOT NULL
              AND created_at >= DATE_SUB(NOW(), INTERVAL 30 DAY)
            GROUP BY
                ROUND(latitude, 2),
                ROUND(longitude, 2)
            HAVING COUNT(*) >= 2
            ORDER BY recent_reports DESC, total_reports DESC
            LIMIT 20
        """)

        location_rows = cursor.fetchall()

        location_predictions = []

        for row in location_rows:
            location_total = int(row["total_reports"] or 0)
            location_recent = int(row["recent_reports"] or 0)

            signal = row["average_signal"]
            signal = float(signal) if signal is not None else None

            expected_weekly = location_total / 4

            risk_score = min(
                100,
                round(
                    location_recent * 15
                    + max(0, location_recent - expected_weekly) * 10
                )
            )

            if risk_score >= 70:
                risk_level = "High"
            elif risk_score >= 35:
                risk_level = "Medium"
            else:
                risk_level = "Low"

            if signal is None:
                quality = "Insufficient Data"
            elif signal >= -85:
                quality = "Good"
            elif signal >= -100:
                quality = "Fair"
            else:
                quality = "Poor"

            location_predictions.append({
                "latitude": float(row["latitude"]),
                "longitude": float(row["longitude"]),
                "total_reports": location_total,
                "recent_reports": location_recent,
                "average_signal": (
                    round(signal, 1) if signal is not None else None
                ),
                "quality": quality,
                "risk_score": risk_score,
                "risk_level": risk_level
            })

        # 5. Count quality categories.
        quality_counts = {
            "Good": 0,
            "Fair": 0,
            "Poor": 0,
            "Insufficient Data": 0
        }

        for item in location_predictions:
            quality_counts[item["quality"]] += 1

        # 6. Generate recommendations based on observed data.
        recommendations = []

        if total == 0:
            recommendations.append(
                "Submit network reports and collect measurements "
                "to begin network quality analysis."
            )
        else:
            if overall_quality == "Poor":
                recommendations.append(
                    "The average recorded signal is weak. "
                    "Investigate locations with poor signal readings."
                )
            elif overall_quality == "Fair":
                recommendations.append(
                    "Average recorded signal is moderate. "
                    "Monitor areas with repeated complaints."
                )
            elif overall_quality == "Good":
                recommendations.append(
                    "Average recorded signal is good. "
                    "Continue monitoring for changes."
                )
            else:
                recommendations.append(
                    "More signal measurements are needed "
                    "to estimate overall network quality."
                )

            if trend_direction == "Increasing":
                recommendations.append(
                    "Complaint activity is increasing. "
                    "Prioritize investigation of recently affected areas."
                )
            elif trend_direction == "Decreasing":
                recommendations.append(
                    "Complaint activity is decreasing. "
                    "Continue monitoring to confirm this trend."
                )
            else:
                recommendations.append(
                    "Complaint activity is relatively stable."
                )

            high_risk = sum(
                1 for item in location_predictions
                if item["risk_level"] == "High"
            )

            if high_risk:
                recommendations.append(
                    f"{high_risk} location group(s) have high "
                    "complaint risk and should be investigated."
                )

        return jsonify({
            "success": True,
            "model": "Historical Network Quality Heuristic",
            "notice": (
                "Estimates use crowdsourced reports and available signal "
                "readings. They do not represent verified telecom "
                "infrastructure measurements."
            ),
            "summary": {
                "total_reports": total,
                "reports_7_days": recent,
                "reports_30_days": monthly,
                "average_signal": (
                    round(average_signal, 1)
                    if average_signal is not None else None
                ),
                "overall_quality": overall_quality,
                "trend_direction": trend_direction,
                "estimated_reports_next_week": estimated_next_week
            },
            "quality_distribution": quality_counts,
            "trends": trends,
            "locations": location_predictions,
            "recommendations": recommendations
        }), 200

    except Exception:
        app.logger.exception("Mobile network predictions failed")

        return jsonify({
            "success": False,
            "message": "Unable to generate network predictions."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()

# ==========================================
# 3. HOME ENDPOINT
# ==========================================

@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "message": "EthioNet Monitor API is running!"
    })


# ==========================================
# 4. TEST DATABASE CONNECTION
# ==========================================

@app.route("/api/test-db", methods=["GET"])
def test_database():
    try:
        connection = get_connection()
        connection.close()
        return jsonify({
            "success": True,
            "message": "MySQL database connected successfully!"
        })
    except mysql.connector.Error as error:
        app.logger.exception("Database connection test failed")
        return jsonify({
            "success": False,
            "message": str(error)
        }), 500


# ==========================================
# 5. AI CLASSIFICATION HELPER
# ==========================================

def get_ai_prediction(description):
    if not description or not description.strip():
        return None, None

    try:
        result = classify_complaint(description)
        return (
            result["predicted_category"],
            result["confidence"]
        )
    except Exception:
        app.logger.exception("AI classification error")
        return None, None


# ==========================================
# 6. SUBMIT NETWORK REPORT (PUBLIC FOR MOBILE)
# ==========================================

@app.route("/api/reports", methods=["POST"])
def submit_report():
    user_id = get_authenticated_user()

    if user_id is None:
        return jsonify({
            "success": False,
            "message": "Please log in before submitting a report."
        }), 401

    data = request.get_json(silent=True)

    issue_type = data.get("issue_type")
    description = data.get("description", "")
    network_type = data.get("network_type")

    if not isinstance(issue_type, str) or not issue_type.strip():
        return jsonify({
            "success": False,
            "message": "Issue type is required."
        }), 400

    if not isinstance(description, str):
        return jsonify({
            "success": False,
            "message": "Description must be text."
        }), 400

    if network_type is not None and not isinstance(network_type, str):
        return jsonify({
            "success": False,
            "message": "Network type must be text."
        }), 400

    try:
        latitude = data.get("latitude")
        longitude = data.get("longitude")
        signal_dbm = data.get("signal_dbm")

        latitude = float(latitude) if latitude is not None else None
        longitude = float(longitude) if longitude is not None else None
        signal_dbm = int(signal_dbm) if signal_dbm is not None else None

        if latitude is not None and not -90 <= latitude <= 90:
            raise ValueError("Invalid latitude.")
        if longitude is not None and not -180 <= longitude <= 180:
            raise ValueError("Invalid longitude.")

    except (ValueError, TypeError):
        return jsonify({
            "success": False,
            "message": "Invalid user ID, GPS coordinates, or signal strength."
        }), 400

    ai_category, ai_confidence = get_ai_prediction(description)
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()
        cursor.execute(
            """
            INSERT INTO network_reports
            (
                user_id, issue_type, description, latitude, longitude,
                network_type, signal_dbm, ai_category, ai_confidence
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                user_id, issue_type.strip(), description.strip(),
                latitude, longitude, network_type, signal_dbm,
                ai_category, ai_confidence
            )
        )
        connection.commit()

        return jsonify({
            "success": True,
            "message": "Network report submitted successfully!",
            "report_id": cursor.lastrowid,
            "ai_category": ai_category,
            "ai_confidence": ai_confidence
        }), 201

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()
        app.logger.exception("Could not save network report")
        return jsonify({
            "success": False,
            "message": "Unable to save the report."
        }), 500
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 7. GET ALL REPORTS (ADMIN ONLY)
# ==========================================

@app.route("/api/reports", methods=["GET"])
@admin_required
def get_reports():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)
        
        cursor.execute("""
            SELECT
                id,
                user_id,
                issue_type,
                description,
                latitude,
                longitude,
                network_type,
                signal_dbm,
                ai_category,
                ai_confidence,
                verified_category,
                ai_review_status,
                reviewed_at,
                status,
                created_at
            FROM network_reports
            ORDER BY created_at DESC
        """)
        reports = cursor.fetchall()

        for report in reports:
            if not report["ai_category"] and report["description"]:
                category, confidence = get_ai_prediction(
                    report["description"]
                )
                if category is not None:
                    cursor.execute("""
                        UPDATE network_reports
                        SET ai_category = %s, ai_confidence = %s
                        WHERE id = %s AND ai_category IS NULL
                    """, (category, confidence, report["id"]))
                    report["ai_category"] = category
                    report["ai_confidence"] = confidence

        connection.commit()

        for report in reports:
            if report["created_at"]:
                report["created_at"] = report["created_at"].isoformat()
            if report["ai_confidence"] is not None:
                report["ai_confidence"] = float(report["ai_confidence"])

        return jsonify({"success": True, "reports": reports})

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()
        app.logger.exception("Could not retrieve reports")
        return jsonify({
            "success": False,
            "message": "Unable to retrieve reports."
        }), 500
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 8. ADMIN DASHBOARD (ADMIN ONLY)
# ==========================================

@app.route("/admin")
@admin_required
def admin_dashboard():
    return render_template("admin.html")



# ==========================================
# 9. UPDATE REPORT STATUS (ADMIN ONLY)
# ==========================================

@app.route("/api/reports/<int:report_id>/status", methods=["PUT"])
@admin_required
def update_report_status(report_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "success": False,
            "message": "Valid JSON data is required."
        }), 400

    new_status = data.get("status")
    allowed_statuses = ["Pending", "In Progress", "Resolved"]

    if new_status not in allowed_statuses:
        return jsonify({
            "success": False,
            "message": "Invalid report status."
        }), 400

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # Find report owner and previous status.
        cursor.execute("""
            SELECT user_id, status
            FROM network_reports
            WHERE id = %s
        """, (report_id,))

        report = cursor.fetchone()

        if report is None:
            return jsonify({
                "success": False,
                "message": "Report not found."
            }), 404

        user_id, old_status = report

        # Update status only when it changes.
        if old_status == new_status:
            return jsonify({
                "success": True,
                "message": "Report already has this status.",
                "report_id": report_id,
                "status": new_status,
                "notification_created": False
            }), 200

        cursor.execute("""
            UPDATE network_reports
            SET status = %s
            WHERE id = %s
        """, (new_status, report_id))

        # Create notification for the report owner.
        notification_created = user_id is not None

        if notification_created:
            cursor.execute("""
                INSERT INTO notifications (
                    user_id,
                    report_id,
                    title,
                    message,
                    notification_type
                )
                VALUES (%s, %s, %s, %s, %s)
            """, (
                user_id,
                report_id,
                "Report Status Updated",
                "Your network report status changed from "
                + str(old_status) + " to " + new_status + ".",
                "status_update"
            ))

        connection.commit()

        return jsonify({
            "success": True,
            "message": "Report status updated successfully!",
            "report_id": report_id,
            "old_status": old_status,
            "status": new_status,
            "notification_created": notification_created
        }), 200

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()

        app.logger.exception("Could not update report status")

        return jsonify({
            "success": False,
            "message": "Unable to update report status."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 9B. ADMINISTRATOR AI COMPLAINT REVIEW
# ==========================================


@app.route(
    "/api/reports/<int:report_id>/review",
    methods=["PUT"]
)
@admin_required
def review_ai_prediction(report_id):
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "success": False,
            "message": "Valid JSON data is required."
        }), 400

    verified_category = data.get("verified_category")

    allowed_categories = [
        "Slow Internet",
        "Weak Network Signal",
        "No Network",
        "Frequent Disconnection",
        "Unable to Make Calls"
    ]

    if verified_category not in allowed_categories:
        return jsonify({
            "success": False,
            "message": "Invalid complaint category."
        }), 400

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # Find the report owner.
        cursor.execute("""
            SELECT user_id
            FROM network_reports
            WHERE id = %s
        """, (report_id,))

        report = cursor.fetchone()

        if report is None:
            return jsonify({
                "success": False,
                "message": "Report not found."
            }), 404

        user_id = report[0]

        # Update administrator review.
        cursor.execute("""
            UPDATE network_reports
            SET
                verified_category = %s,
                ai_review_status = 'Reviewed',
                reviewed_at = CURRENT_TIMESTAMP
            WHERE id = %s
        """, (verified_category, report_id))

        # Notify the report owner.
        if user_id is not None:
            cursor.execute("""
                INSERT INTO notifications (
                    user_id,
                    report_id,
                    title,
                    message,
                    notification_type
                )
                VALUES (%s, %s, %s, %s, %s)
            """, (
                user_id,
                report_id,
                "Report Reviewed",
                "Your network report has been reviewed. "
                "Verified category: " + verified_category,
                "report_review"
            ))

        connection.commit()

        return jsonify({
            "success": True,
            "message": "AI prediction reviewed successfully.",
            "report_id": report_id,
            "verified_category": verified_category,
            "ai_review_status": "Reviewed",
            "notification_created": user_id is not None
        }), 200

    except mysql.connector.Error:
        if connection and connection.is_connected():
            connection.rollback()

        app.logger.exception("Could not review AI prediction")

        return jsonify({
            "success": False,
            "message": "Unable to save AI review."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 10. TEST AI CLASSIFICATION (ADMIN ONLY)
# ==========================================


@app.route("/api/ai/classify", methods=["POST"])
@admin_required
def classify_report():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "success": False,
            "message": "Valid JSON data is required."
        }), 400

    description = data.get("description")

    if not isinstance(description, str) or not description.strip():
        return jsonify({
            "success": False,
            "message": "Complaint description is required."
        }), 400

    try:
        result = classify_complaint(description)

        confidence = result["confidence"]

        # Confidence-based review decision
        if confidence >= 70:
            review_status = "High Confidence"
            requires_review = False

        elif confidence >= 40:
            review_status = "Needs Review"
            requires_review = True

        else:
            review_status = "Low Confidence"
            requires_review = True

        return jsonify({
            "success": True,
            "original_description": description,
            "predicted_category": result["predicted_category"],
            "confidence": confidence,
            "review_status": review_status,
            "requires_review": requires_review
        }), 200

    except Exception as e:
        return jsonify({
            "success": False,
            "message": str(e)
        }), 500

# ==========================================
# 11. AI MODEL EVALUATION (ADMIN ONLY)
# ==========================================

@app.route("/api/ai/evaluation", methods=["GET"])
@admin_required
def ai_evaluation():

    try:
        metrics = evaluate_model()

        categories = sorted({
            category for _, category in training_data
        })

        return jsonify({
            "success": True,
            "model": "TF-IDF + Logistic Regression",
            "training_examples": len(training_data),
            "number_of_categories": len(categories),
            "categories": categories,
            "evaluation": metrics
        }), 200

    except Exception:
        app.logger.exception("AI model evaluation failed")

        return jsonify({
            "success": False,
            "message": "Unable to evaluate the AI model."
        }), 500
        
@app.route("/api/ai/confusion-matrix", methods=["GET"])
@admin_required
def ai_confusion_matrix():
    try:
        result = evaluate_confusion_matrix()

        return jsonify({
            "success": True,
            "matrix": result["matrix"],
            "labels": result["labels"],
            "total_samples": result["total_samples"]
        }), 200

    except Exception:
        app.logger.exception("AI confusion matrix failed")

        return jsonify({
            "success": False,
            "message": "Unable to generate confusion matrix."
        }), 500


# ==========================================
# MOBILE AI HOTSPOTS (READ-ONLY)
# ==========================================

@app.route("/api/mobile/hotspots", methods=["GET"])
def mobile_hotspots():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)

        cursor.execute("""
            SELECT id, latitude, longitude, issue_type, ai_category
            FROM network_reports
            WHERE latitude IS NOT NULL
              AND longitude IS NOT NULL
            ORDER BY created_at DESC
        """)

        reports = cursor.fetchall()

        result = detect_hotspots(
            reports,
            radius_km=2,
            min_samples=3
        )

        return jsonify(result), 200

    except Exception:
        app.logger.exception("Mobile hotspot detection failed")
        return jsonify({
            "success": False,
            "message": "Unable to retrieve network hotspots."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection and connection.is_connected():
            connection.close()

# ==========================================
# 11. AI HOTSPOT DETECTION (ADMIN ONLY)
# ==========================================

@app.route("/api/ai/hotspots", methods=["GET"])
@admin_required
def get_hotspots():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)
        cursor.execute("""
            SELECT id, latitude, longitude, issue_type, ai_category
            FROM network_reports
            WHERE latitude IS NOT NULL AND longitude IS NOT NULL
            ORDER BY created_at DESC
        """)
        reports = cursor.fetchall()

        result = detect_hotspots(
            reports,
            radius_km=2,
            min_samples=3
        )
        return jsonify(result), 200

    except Exception:
        app.logger.exception("Hotspot detection failed")
        return jsonify({
            "success": False,
            "message": "Unable to detect network hotspots."
        }), 500
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 12. NETWORK PROBLEM DISTRIBUTION (ADMIN ONLY)
# ==========================================

@app.route("/api/analytics/problem-distribution", methods=["GET"])
@admin_required
def problem_distribution():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor(dictionary=True)
        cursor.execute("""
            SELECT
                COALESCE(NULLIF(ai_category, ''), issue_type) AS category,
                COUNT(*) AS report_count
            FROM network_reports
            GROUP BY category
            ORDER BY report_count DESC
        """)
        results = cursor.fetchall()

        distribution = [
            {
                "category": row["category"],
                "count": int(row["report_count"])
            }
            for row in results
        ]

        return jsonify({
            "success": True,
            "total_reports": sum(item["count"] for item in distribution),
            "distribution": distribution
        }), 200
    except mysql.connector.Error:
        app.logger.exception("Problem distribution query failed")
        return jsonify({
            "success": False,
            "message": "Unable to load problem distribution."
        }), 500
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


# ==========================================
# 13. NETWORK REPORT TRENDS (ADMIN ONLY)
# ==========================================

@app.route("/api/analytics/report-trends", methods=["GET"])
@admin_required
def report_trends():
    connection = None
    cursor = None

    try:
        period = request.args.get("period", "daily").lower()

        # These SQL expressions are fixed server-side choices.
        if period == "daily":
            date_format = "%Y-%m-%d"
            group_by = "DATE(created_at)"
        elif period == "weekly":
            date_format = "%x-W%v"
            group_by = "YEARWEEK(created_at, 3)"
        elif period == "monthly":
            date_format = "%Y-%m"
            group_by = "DATE_FORMAT(created_at, '%Y-%m')"
        else:
            return jsonify({
                "success": False,
                "message": "Invalid period. Use daily, weekly or monthly."
            }), 400

        connection = get_connection()
        cursor = connection.cursor(dictionary=True)
        cursor.execute(f"""
            SELECT
                DATE_FORMAT(MIN(created_at), '{date_format}') AS report_date,
                COUNT(*) AS total_reports
            FROM network_reports
            GROUP BY {group_by}
            ORDER BY MIN(created_at) ASC
        """)
        rows = cursor.fetchall()

        trends = [
            {
                "date": row["report_date"],
                "count": int(row["total_reports"])
            }
            for row in rows
        ]

        return jsonify({
            "success": True,
            "period": period,
            "total_reports": sum(item["count"] for item in trends),
            "trends": trends
        }), 200
    except mysql.connector.Error:
        app.logger.exception("Report trends query failed")
        return jsonify({
            "success": False,
            "message": "Unable to load report trends."
        }), 500
    finally:
        if cursor:
            cursor.close()
        if connection and connection.is_connected():
            connection.close()


@app.route("/api/ai/category-performance", methods=["GET"])
@admin_required
def ai_category_performance():
    try:
        results = evaluate_category_performance()

        return jsonify({
            "success": True,
            "categories": results,
            "total_samples": sum(
                item["support"] for item in results
            )
        }), 200

    except Exception:
        app.logger.exception("Category performance evaluation failed")

        return jsonify({
            "success": False,
            "message": "Unable to evaluate category performance."
        }), 500

if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=int(os.environ.get("PORT", 5000)),
        debug=os.environ.get("FLASK_DEBUG", "false").lower() == "true"
    )
